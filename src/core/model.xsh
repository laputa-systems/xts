##! Shared syntax and program identities.
## Zero-based program file slot.
export nominal type FileId = {index: Int}

## Statement slot scoped to one file.
export nominal type NodeId = {file: FileId, index: Int}

## Half-open UTF-8 byte range.
export type Span = {start: Int, end: Int}

## Immutable source bytes decoded as UTF-8.
export type Source = {id: FileId, name: Str, text: Str}

## A named type with at most one primitive type argument.
export type TypeRef = {name: Str, argument: Str}

## The receiver ends before trivia preceding the access dot.
export type AccessSegment = {name: Str, receiver: Span}

## Name of an imported member and its local binding, including aliases.
export type ImportSite = {member: Span, local: Span}

## Initializers retain their spelling in Statement.value for emission.
export enum Argument { NumericArgument, QuotedArgument, EmptyObject, Access(Str, List[AccessSegment]) }

## Binding site, annotation alternatives and initializer or identity argument.
export type Call = {site: Span, targets: List[TypeRef], argument: Argument}

## A required named property with one type reference.
export type Property = {name: Str, target: TypeRef}

## Literal type spellings preserve delimiters and escapes for source operations.
export enum LiteralType { StringLiteral(Str), NumberLiteral(Str), BooleanLiteral(Bool), NullLiteral }

## Raw template segments include their delimiters. Cooked text excludes them.
export type TemplateText = {raw: Str, cooked: Str}

## A type substitution and the following template middle or tail.
export type TemplateSpan = {target: SignatureType, literal: TemplateText}

## Object types and interfaces preserve member order.
export type TypeMembers = List[InterfaceMember]

## Type parameter bounds and defaults are independent.
export type TypeParameter = {name: Str, constraint: SignatureType?, fallback: SignatureType?, modifiers: List[Str]}

## Declaration-file type aliases keep the full right-hand type.
export type AliasDeclaration = {exported: Bool, type_parameters: List[TypeParameter], target: SignatureType}

## Receiver and rest parameters cannot carry an optional marker.
export enum ParameterKind { RequiredParameter, OptionalParameter, ThisParameter, RestParameter }

## A parameter in a declaration or function type.
export type Parameter = {name: Str, kind: ParameterKind, target: SignatureType}

## A tuple element can be named independently of its optional or rest marker.
export enum TupleMarker { FixedElement, OptionalElement, RestElement }

## Tuple elements preserve label, modifier and type in source order.
export type TupleElement = {label: Str?, marker: TupleMarker, target: SignatureType}

## A mapped type binds a name to each key. Each marker is empty or its written spelling, such as readonly, -readonly, ? or +?.
export type Mapping = {name: Str, keys: SignatureType, target: SignatureType?, rename: SignatureType? = null, readonly: Str = "", optional: Str = ""}

## Declaration types retain operator nesting, union order and mapped bindings.
export enum SignatureType {
  TypePredicate(Str, SignatureType),
  Assertion(Str, SignatureType?),
  NamedType(List[Str], List[SignatureType]),
  FunctionType(List[TypeParameter], List[Parameter], SignatureType),
  ConstructorType(List[TypeParameter], List[Parameter], SignatureType, Bool),
  ParenthesizedType(SignatureType),
  ObjectType(TypeMembers),
  InferType(Str, SignatureType?),
  TypeOfImport(Str, List[Str], List[SignatureType]),
  TypeQuery(List[Str], List[SignatureType]),
  UniqueSymbol,
  KeyOf(SignatureType),
  IndexedAccess(SignatureType, SignatureType),
  ArrayType(SignatureType),
  TupleType(List[TupleElement]),
  ReadonlyType(SignatureType),
  UnionType(List[SignatureType]),
  IntersectionType(List[SignatureType]),
  MappedType(Mapping),
  ConditionalType(SignatureType, SignatureType, SignatureType, SignatureType),
  ThisType,
  LiteralTypeNode(LiteralType),
  ImportedType(Str, List[Str], List[SignatureType]),
  TemplateType(TemplateText, List[TemplateSpan]),
}

## Function declarations retain source order for type parameters and arguments.
export type Signature = {exported: Bool, type_parameters: List[TypeParameter], parameters: List[Parameter], result: SignatureType, default_export: Bool = false}

## Ambient fields may omit their type. Methods retain their call signature.
export enum ClassMemberKind { Field(SignatureType?), Method(Signature) }

## Private and static modifiers are independent.
export type ClassMember = {name: Str, private: Bool, static: Bool, kind: ClassMemberKind}

## Ambient class syntax retains ordered members, generic parameters and a named base.
export type ClassDeclaration = {exported: Bool, type_parameters: List[TypeParameter], base: TypeRef?, members: List[ClassMember]}

## Source variance modifiers on a single interface type parameter.
export enum Variance { Unspecified, In, Out, InOut }

## The statement annotation holds the parameter name as for Generic.
export type GenericDeclaration = {exported: Bool, variance: Variance, base: TypeRef?, properties: TypeMembers}

## Interface declarations with multiple parameters, constraints or parameterized bases.
export type InterfaceTemplate = {exported: Bool, parameters: List[TypeParameter], bases: List[SignatureType], members: TypeMembers}

## Interface members in declaration order and the visibility of their containing type.
export type Shape = {properties: List[Property], exported: Bool}

## Index signatures retain the key binding and the ordered union of result types.
export type IndexSignature = {name: Str, key: TypeRef, targets: List[TypeRef]}

## Required, optional and indexed members remain distinct in source order.
export enum InterfaceMember {
  RequiredProperty(Property),
  OptionalProperty(Property),
  IndexMember(IndexSignature),
  LiteralProperty(Str, Bool, LiteralType),
  TypedProperty(Str, Bool, SignatureType),
  MethodSignature(Str, Signature),
  CallSignature(Signature),
  ConstructSignature(Signature),
  ComputedMethod(List[Str], Bool, Signature),
  ComputedProperty(List[Str], Bool, SignatureType),
  OptionalMethod(Str, Signature),
  Accessor(Str, Bool, Signature),
  TypedIndex(Str, SignatureType, SignatureType),
  ReadonlyMember(InterfaceMember),
}

## Declaration-file interfaces with heritage or non-required members are syntax only.
export type InterfaceDeclaration = {exported: Bool, bases: List[TypeRef], members: TypeMembers}

## The declaration keyword determines the variable binding.
export enum VariableKind { Var, Let, Const, Using, AwaitUsing }

## Ambient declarations retain their visibility and ordered type alternatives.
export type Variable = {binding: VariableKind, exported: Bool, targets: List[TypeRef]}

## Explicit type-only bindings carry no runtime module dependency.
export enum TypeClause { NamedImport, NamedExport, StarExport }

## The operator determines whether a setter reads the previous value.
export enum AssignmentOperator {
  Assign, AddAssign, SubtractAssign, MultiplyAssign, DivideAssign, RemainderAssign, ExponentAssign,
  ShiftLeftAssign, ShiftRightAssign, UnsignedShiftRightAssign, BitwiseAndAssign, BitwiseOrAssign, BitwiseXorAssign,
  LogicalAndAssign, LogicalOrAssign, NullishAssign,
}

## An increment or decrement, prefix or postfix.
export enum UpdateOperator { Increment, Decrement }

## Unary operators other than logical negation, typeof and delete.
export enum UnaryOperator { Plus, Minus, BitwiseNot, VoidOperator }

## A setter writes an integer to its number parameter or a module binding.
export type Setter = {parameter: Parameter?, target: Str, operation: AssignmentOperator, value: Int}

## An ambient namespace retains the ordered statements of its declaration block.
export type Namespace = {exported: Bool, body: List[Statement]}

## The alias name belongs to the statement and the target is a qualified entity name.
export type ImportAlias = {exported: Bool, path: List[Str]}

## A for-of loop binds one identifier from a named iterable.
export type Iteration = {binding: VariableKind, name: Str, iterable: Str}

## Ordered statements in a zero-parameter procedure.
export enum BodyStatement { MethodCall(Str, Str), ForOf(Iteration, List[BodyStatement]) }

## Binary operators admitted by the source expression parser.
export enum BinaryOperator {
  LogicalOr, LogicalAnd, StrictEqual, NotEqual, StrictNotEqual, InstanceOf, UnsignedShiftRight, InOperator,
  NullishCoalescing, Add, Subtract, Multiply, Divide, Remainder, Exponent, Less, Greater, LessEqual, GreaterEqual,
  LooseEqual, ShiftLeft, ShiftRight, BitwiseAnd, BitwiseOr, BitwiseXor,
}

## A missing initializer denotes a shorthand property reading the same name. An empty name marks a spread element whose operand is the initializer. A shorthand in an assignment pattern may have a fallback. A name is the key's written spelling, quotes included, or empty when a computed key holds the expression.
export type ObjectElement = {name: Str, initializer: ValueExpression?, computed: ValueExpression? = null, fallback: ValueExpression? = null, at: Int = 0, written: Str = ""}

## A shorthand property binds the key itself; a rename binds the pattern after the colon, which may repeat the key. The key is its spelling, quotes included, or empty when a computed key holds the expression; a name key written with Unicode escapes keeps the written spelling in written. A rest property is written with a leading `...`, and its key is the name written before a colon in `{ ...name: target }`, otherwise empty.
export type PatternProperty = {key: Str, target: Pattern, fallback: ValueExpression?, computed: ValueExpression? = null, renamed: Bool = false, rest: Bool = false, written: Str = "", span: Span? = null}

## An elision has no target. A default applies when the source element is undefined, and a rest element is written with a leading `...`.
export type PatternElement = {target: Pattern?, fallback: ValueExpression?, rest: Bool = false}

## Binding patterns keep names, renames, defaults and rest targets in source order. NamePattern keeps the written spelling of an identifier with Unicode escapes; pattern_names decodes it.
export enum Pattern { NamePattern(Str), ObjectPattern(List[PatternProperty], Bool), ArrayPattern(List[PatternElement], Bool) }

## Parameters bind a pattern. The receiver parameter binds the name this and is erased.
export type ParameterBinding = {target: Pattern, kind: ParameterKind, annotation: SignatureType?, fallback: ValueExpression?, decorators: List[ValueExpression] = []}

## Methods, object literal accessors, function expressions, arrows and local declarations share one body representation.
export enum FunctionForm { MethodForm, GetterForm, SetterForm, ExpressionForm, ArrowForm, DeclarationForm }

## The name is empty for anonymous forms. Type parameters and annotations are erased in JavaScript. An async function and a generator keep their markers.
export type FunctionValue = {
  form: FunctionForm,
  asynchronous: Bool,
  name: Str,
  type_parameters: List[TypeParameter],
  parameters: List[ParameterBinding],
  result: SignatureType?,
  body: ArrowBody,
  bare_parameter: Bool = false,
  generator: Bool = false,
}

## One binding of a let, const or var statement.
export type Declarator = {target: Pattern, annotation: SignatureType?, initializer: ValueExpression?}

## A substitution and the template text that follows it.
export type TemplateValueSpan = {value: ValueExpression, literal: TemplateText}

## The binding is absent for a catch clause without a parameter.
export type CatchClause = {binding: Pattern?, body: Suite, fallback: ValueExpression? = null}

## Nested expressions retain evaluation order through type erasure. Omitted is an array hole. A yield without an operand has none, and a delegating yield is written with a star. ReadName keeps the written spelling of an identifier with Unicode escapes; plain_name decodes it.
export enum ValueExpression {
  ReadName(Str), AsExpression(ValueExpression, SignatureType), Negate(ValueExpression), TypeOfValue(ValueExpression),
  Scalar(LiteralType), PropertyAccess(ValueExpression, Str), ParenthesizedValue(ValueExpression),
  Binary(ValueExpression, BinaryOperator, ValueExpression),
  ObjectLiteral(List[ObjectElement], Layout),
  Indexed(ValueExpression, ValueExpression), Construct(ValueExpression, List[ValueExpression]?), Apply(ValueExpression, List[ValueExpression]),
  ArrayLiteral(List[ValueExpression], Layout), NonNull(ValueExpression), FunctionExpression(FunctionValue),
  Assignment(ValueExpression, AssignmentOperator, ValueExpression), Update(ValueExpression, UpdateOperator), DeleteValue(ValueExpression),
  Ternary(ValueExpression, ValueExpression, ValueExpression), NewTarget, InvalidNewMeta(Str), TemplateValue(TemplateText, List[TemplateValueSpan]),
  Unary(UnaryOperator, ValueExpression), PrefixUpdate(UpdateOperator, ValueExpression), Sequence(ValueExpression, ValueExpression),
  OptionalAccess(ValueExpression, Str), OptionalIndex(ValueExpression, ValueExpression), OptionalCall(ValueExpression, List[ValueExpression]),
  SpreadValue(ValueExpression), AwaitValue(ValueExpression), RegularExpression(Str), ClassExpression(Str, ClassImplementation),
  TaggedTemplate(ValueExpression, TemplateText, List[TemplateValueSpan]), Omitted, ImportMeta, InvalidImportMeta(Str), ImportCall(Str, List[ValueExpression]),
  YieldValue(ValueExpression?, Bool), PrivateName(Str),
  JsxElement(Str, List[JsxAttribute], List[JsxChild]), JsxSelfClosing(Str, List[JsxAttribute]), JsxFragment(List[JsxChild]),
}

## A JSX attribute value keeps string spelling, an embedded expression or a nested element.
export enum JsxAttributeValue { JsxString(Str), JsxAttributeExpression(ValueExpression?), JsxAttributeElement(ValueExpression) }

## A JSX attribute is named with an optional value, or a spread expression.
export enum JsxAttribute { JsxNamed(Str, JsxAttributeValue?), JsxSpread(ValueExpression) }

## JSX children keep raw text, embedded expressions and nested elements.
export enum JsxChild { JsxText(Str), JsxChildExpression(ValueExpression?), JsxChildElement(ValueExpression) }

## Function bodies preserve evaluation order through the final return.
export type FunctionAction = {binding: Str?, call: ValueExpression}

## The assertion belongs to the returned identifier and is erased for JavaScript.
export type FunctionBody = {actions: List[FunctionAction], returned: Str, assertion: SignatureType?}

## The first clause of a for statement.
export enum ForInit { InitDeclaration(VariableKind, List[Declarator]), InitExpression(ValueExpression) }

## A for-of or for-in loop iterates values or keys. A for-await loop iterates an async source.
export enum ForEachKind { IterateValues, IterateKeys, AwaitValues }

## The loop variable is declared by the head or assigned from an existing reference.
export enum ForEachTarget { Declared(VariableKind, List[Declarator]), Existing(ValueExpression) }

## A statement list as the source spelled it. A bare body is one statement without braces. A braced body is multiline when a line break follows its opening brace.
export type Suite = {statements: List[FunctionStatement], bare: Bool, multiline: Bool}

## Source spelling of a bracketed list. It is multiline when a line break follows the opening bracket, and trailing when a comma precedes the closing one.
export type Layout = {multiline: Bool, trailing: Bool}

## A constant that is known to be one but whose value is not computed is beyond the evaluator. A number holds an integer a double holds exactly, a float holds any other double, and a text holds a string. With none of number, float, text and no such mark, the expression is not a constant.
export type Folded = {number: Int?, text: Str?, beyond: Bool = false, float: Float? = null}

## An enum member keeps its constant value. An initializer that is not a constant by itself is kept instead, and a member after one has neither. Textual marks an initializer written as a string, whose member has no reverse mapping. A numeric member name stores its normalized number text as a numeric scalar in computed.
export type EnumMember = {key: Str, value: Folded, initializer: ValueExpression?, textual: Bool = false, computed: ValueExpression? = null}

## What an erased declaration declared: variables, an ambient namespace, a named class, a function, or with ConstEnumSpace an ambient namespace whose only values are const enums.
export enum Erasure { Variables, Space, Named, Function, ConstEnumSpace }

## An import written inside a block keeps its written parts, source and attributes for printing.
export type BlockImport = {parts: List[Str], specifier: Str, attributes: Str = "", single_quoted: Bool = false, side_effect: Bool = false, phase: Str = ""}

## An export clause written inside a block keeps its written names and optional source.
export type BlockExport = {names: List[Str], specifier: Str = "", attributes: Str = "", single_quoted: Bool = false, trailing: Bool = false, star: Bool = false, star_name: Str = ""}
## Whether an enum is a plain declaration, a const enum, or an ambient declaration whose members fold but emit nothing.
export enum EnumKind { Plain, ConstEnum, AmbientEnum }

## Block statements in a source function preserve execution order. A switch keeps its case block flat, where Case and DefaultCase mark each clause start. An overload signature is erased, and so is an enum marked constant. A namespace keeps its members and the names bound anywhere inside it. An entity import binds a name to a qualified name. An erased declaration keeps the values it names. An exported wrapper keeps a stray export modifier that the checker reports as TS1184 and the printer still writes. A prefixed wrapper keeps a stray async or static modifier that the checker reports as TS1042 or TS1044. A misplaced import or export clause keeps the written module syntax that the checker reports and the printer still writes.
export enum FunctionStatement {
  Conditional(ValueExpression, Suite), ReturnValue(ValueExpression),
  ThrowValue(ValueExpression), Evaluate(ValueExpression),
  LocalType(Str, AliasDeclaration), LocalInterface(Str, InterfaceTemplate), Reassign(Str, ValueExpression),
  IfElse(ValueExpression, Suite, Suite), ReturnVoid,
  Declaration(VariableKind, List[Declarator]), LocalFunction(FunctionValue), LocalClass(Str, ClassImplementation),
  Try(Suite, CatchClause?, Suite?),
  While(ValueExpression, Suite), DoWhile(Suite, ValueExpression), With(ValueExpression, Suite),
  ForLoop(ForInit?, ValueExpression?, ValueExpression?, Suite),
  ForEach(ForEachKind, ForEachTarget, ValueExpression, Suite),
  Switch(ValueExpression, List[FunctionStatement]), Case(ValueExpression), DefaultCase, NestedBlock(Suite),
  Break, Continue, BreakTo(Str), ContinueTo(Str), Labeled(Str, List[FunctionStatement]), EmptyStatement,
  Debugger, OverloadSignature(Str), EnumDeclaration(Str, List[EnumMember], EnumKind),
  NamespaceDeclaration(Str, List[NamespaceMember], List[Str]), EntityImport(Str, List[Str]), Erased(List[Str], Erasure),
  Exported(FunctionStatement), Prefixed(Str, FunctionStatement), AmbientGlobal(List[FunctionStatement]), AmbientModule(Str, List[FunctionStatement]),
  ExportAssignment(ValueExpression), ExportClause(Bool),
  ExportDefaultValue(ValueExpression), ExportDefaultFunction(FunctionValue), AnonymousDefaultClass(ClassImplementation),
  MisplacedImport(BlockImport), MisplacedExport(BlockExport), MisplacedImportEquals(Str, Str),
}

## One statement of a namespace body and whether the namespace exports it. The inner part of a dotted name is its only member.
export type NamespaceMember = {exported: Bool, statement: FunctionStatement, dotted: Bool = false}

## Whether a declaration makes its namespace exist when the program runs, as opposed to one that only holds types.
export pure instantiated(statement: FunctionStatement) -> Bool {
  if let .Prefixed(_, inner) = statement { return instantiated(inner) }
  if let .NamespaceDeclaration(_, members, _) = statement { return [member for member in members if instantiated(member.statement) or (member.exported and member.statement is .EntityImport(_, _))] != [] }
  !(statement is .LocalInterface(_, _) or statement is .LocalType(_, _) or statement is .EntityImport(_, _) or statement is .EnumDeclaration(_, _, .ConstEnum) or statement is .Erased([], _) or statement is .ExportClause(false) or statement is .AmbientGlobal(_) or statement is .AmbientModule(_, _))
}

## A list written on one line without a trailing comma.
export const flat = Layout(multiline: false, trailing: false)

## Braces on one line around these statements.
export pure inline(statements: List[FunctionStatement]) -> Suite {
  Suite(statements:, bare: false, multiline: false)
}

## One statement written without braces.
export pure bare(statements: List[FunctionStatement]) -> Suite {
  Suite(statements:, bare: true, multiline: false)
}

## A class element name is the member's written spelling (an identifier, a private name with its #, a quoted string or a number) or a computed expression.
export enum ElementName { WrittenName(Str), ComputedName(ValueExpression) }

## A field keeps its optional initializer. A method, accessor or constructor shares the function body representation.
export enum ElementKind { InitializedField(ValueExpression?), InstanceMethod(FunctionValue), GetAccessor(FunctionValue), SetAccessor(FunctionValue), ConstructorBody(FunctionValue), AccessorField(ValueExpression?), StaticBlock(Suite), EmptyMember }

## A decorator written on a class element: the offset of its `@` and the start of its expression.
export type DecoratorSite = {at: Int, start: Int}

## Type annotations are erased with the modifiers and overload signatures, so an emitted element keeps only what JavaScript runs; annotation keeps the written type of a field of an ambient class, which is parsed for checking. Modifiers lists the printable words static, async, accessor and export in written order; export is kept where the checker reports TS1031 or TS1039. Decorator sites parallel decorators in source order.
export type ClassElement = {name: ElementName, static: Bool, kind: ElementKind, decorators: List[ValueExpression] = [], modifiers: List[Str] = [], decorator_sites: List[DecoratorSite] = [], annotation: SignatureType? = null, field_type: SignatureType? = null}

## A later base is written after a comma or as another extends clause.
export enum HeritageKind { Extends, Comma }

## A later base of an invalid class heritage, which the checker rejects but the printer keeps.
export type HeritagePart = {kind: HeritageKind, value: ValueExpression}

## A source class declaration. The name is empty only for an anonymous default export. Modifiers lists printable words kept from invalid syntax, such as async. Decorators were written before export and export_decorators after it, where they print between export and default; default_after_decorators marks export @dec default.
export type ClassImplementation = {
  exported: Bool,
  default_export: Bool,
  type_parameters: List[TypeParameter],
  base: ValueExpression?,
  elements: List[ClassElement],
  decorators: List[ValueExpression] = [],
  export_decorators: List[ValueExpression] = [],
  default_after_decorators: Bool = false,
  heritage: List[HeritagePart] = [],
  modifiers: List[Str] = [],
}

## A named function with a block body may be the module's default export.
export type FunctionImplementation = {
  default_export: Bool,
  type_parameters: List[TypeParameter],
  parameters: List[Parameter],
  result: SignatureType?,
  body: Suite,
}

## Parenthesized arrow parameters may obtain their type from the declaration context.
export type ArrowParameter = {name: Str, target: SignatureType?}

## A concise expression returns its result implicitly.
export enum ArrowBody { ArrowBlock(Suite), Concise(ValueExpression) }

## Keep annotations distinct from the value for erasure and later checking.
export type ArrowDeclaration = {
  exported: Bool,
  target: SignatureType?,
  parameters: List[ArrowParameter],
  result: SignatureType?,
  body: ArrowBody,
}

## Statement forms accepted by the shared frontend. A module statement reuses the function-body forms for a declaration or a statement at the top level and carries its export modifier. A default or namespace import binds its name. A local export names the exported binding and keeps the local one in the value. An export default holds its expression, and a default function declaration its function, whose name is empty when it has none.
export enum Kind { Identity, Import(ImportSite), SideEffectImport, ModuleMarker, Reexport, ExportAll, TypeOnly(TypeClause), ExportInteger(Span), ExportString(Span), ExportLet(Int), ArrowLet(ArrowDeclaration), ExportConstruction(List[Str], List[SignatureType]), ExportSetter(Setter), ExportProcedure(List[BodyStatement]), Invoke(Int?), IdentifierExpression, ExportMemberCall(List[Str], List[Str]), Constant(Call), Print, PrintInteger(Int), Declare(Signature), Ambient(Variable), AmbientTyped(VariableKind, Bool, SignatureType), AmbientLiteral(VariableKind, Bool, LiteralType), AmbientInitializer(Bool, LiteralType), AmbientClass(ClassDeclaration), Interface(Shape), Generic(Shape), AmbientInterface(InterfaceDeclaration), AmbientNamespace(Namespace), ImportEquals(ImportAlias), ExportEquals, TypeAlias(AliasDeclaration), GenericInterface(GenericDeclaration), TemplateInterface(InterfaceTemplate), ExportFunction(Signature, FunctionBody), Overload(Signature), Implementation(FunctionImplementation), ClassDeclared(ClassImplementation), ModuleStatement(Bool, FunctionStatement), DefaultImport, NamespaceImport, LocalExport, ExportDefault(ValueExpression), AmbientVariable(VariableKind, Bool, SignatureType), DefaultFunction(FunctionValue), NamespaceExport }

## Syntax errors and unsupported features have different command statuses.
export enum Category { Syntax, Semantic, Unsupported, Internal }

## A diagnostic belongs to one source and a half-open byte range.
export type Diagnostic = {category: Category, code: Str, message: Str, file: FileId, span: Span}

## Generic carries the payload and recursive field names. Constant carries the binding span, targets and access path. An import or re-export keeps its attribute clause as written, from `with` on, when it has one, the quote that delimits its specifier, and whether its named list ends with a comma. A phase is source or defer. Statements of one declaration share a span. A default import keeps the span of its binding name in name_span, and a named import or re-export keeps the span of its imported or exported member name there. An ambient variable and a global augmentation are erased and not modeled. An import written with an `export` modifier reports TS1191 and stays printed with the modifier. Extra exports counts repeated `export` modifiers that the checker reports as TS1030 and the printer still writes.
export type Statement = {kind: Kind, span: Span, name: Str, annotation: Str, value: Str, specifier: Str, attributes: Str = "", single_quoted: Bool = false, trailing: Bool = false, phase: Str = "", name_span: Span? = null, exported: Bool = false, extra_exports: Int = 0, prefix: Str = ""}

## A bare non-typeof import type node, with the offset of its `import` keyword and the unquoted specifier.
export type ImportTypeSite = {specifier: Str, start: Int}

## One type argument of a call expression with its source span.
export type CallTypeArgument = {target: SignatureType, span: Span}

## A call expression's argument list range and the spans of its arguments, with its type arguments when written.
export type CallSite = {start: Int, end: Int, arguments: List[Span], type_arguments: List[CallTypeArgument] = []}

## A call expression recorded for semantic checking of a linked module: its callee expression, argument and type-argument spans, scope chain and whether it constructs a type.
export type CallCheckSite = {callee: ValueExpression, argument_spans: List[Span], arguments: List[ValueExpression] = [], type_arguments: List[CallTypeArgument] = [], scopes: List[Int] = [], construct: Bool = false}

## A comment directive ignores errors on the following code line or expects one there.
export enum DirectiveKind { Ignore, ExpectError }

## A `@ts-ignore` or `@ts-expect-error` comment and the byte range of the line its directive text sits on.
export type Directive = {kind: DirectiveKind, span: Span}

## What an ambient module declaration exports: a function keeps its call signature, a variable its declared type, a class its declaration, and any other shape stays opaque to the checker.
export enum AmbientExportKind {
  AmbientCall(Signature),
  AmbientBinding(VariableKind, SignatureType),
  AmbientShape(ClassDeclaration),
  AmbientTemplate(InterfaceTemplate),
  AmbientAlias(AliasDeclaration),
  AmbientUnknown,
}

## One exported name of a `declare module` body, with its declared shape and written span.
export type AmbientExport = {name: Str, kind: AmbientExportKind, span: Span}

## An ambient module declaration: its external module name, exported members in source order and the span of its declaration.
export type AmbientModuleRecord = {name: Str, exports: List[AmbientExport], span: Span}

## An ambient function declaration of a declaration file outside an ambient module body.
export type AmbientFunction = {name: Str, signature: Signature, span: Span}

## Diagnostics are in discovery order. Template breaks are the source offsets that start a line inside a value template, ascending. Withheld lists the checker errors of a declaration file, which skipLibCheck hides. Checks lists a semantic diagnostic the parser kept when it was asked to check without blocking emit. Import types lists bare import type nodes without a qualifier, in source order. Ambient modules lists the `declare module` bodies of a declaration file with their exported shapes.
export type Parsed = {source: Source, statements: List[Statement], diagnostics: List[Diagnostic], template_breaks: List[Int] = [], module_await: Bool = false, withheld: List[Diagnostic] = [], checks: List[Diagnostic] = [], import_types: List[ImportTypeSite] = [], directives: List[Directive] = [], calls: List[CallSite] = [], body_calls: List[CallSite] = [], ambient_modules: List[AmbientModuleRecord] = [], ambient_functions: List[AmbientFunction] = [], ambient_templates: List[AmbientTemplateSite] = [], ambient_aliases: List[AmbientAliasSite] = []}

## Program-local symbol slot.
export nominal type SymbolId = {generation: Int, index: Int}

## Program-local type slot.
export nominal type TypeId = {generation: Int, index: Int}

## Semantic links for one syntax node.
export type Binding = {node: NodeId, symbol: SymbolId, target: TypeId}

## Published files and generation-local links.
export type Graph = {generation: Int, files: List[Parsed], symbol_count: Int, type_count: Int, bindings: List[Binding]}

## Reject invalid slots or stale links without publishing them.
export pure bind_node(graph: Graph, binding: Binding) -> Graph {
  var next = graph
  let {node: {file: {index: file, ..}, index, ..}, ..} = binding
  return graph when file < 0 or file >= graph.files.len()
  if graph.files[file].source.id != binding.node.file or index < 0 or index >= graph.files[file].statements.len() {
    return graph
  }

  if binding.symbol.generation != graph.generation or binding.target.generation != graph.generation { return graph }
  return graph when binding.symbol.index < 0 or binding.target.index < 0
  return graph when binding.symbol.index >= graph.symbol_count or binding.target.index >= graph.type_count
  next.bindings += [binding]
  next
}

## Names a statement binds with let or const, in source order.
export pure lexical_names(statement: FunctionStatement) -> List[Str] {
  match statement {
    Exported(inner) | Prefixed(_, inner) => lexical_names(inner)
    LocalClass(name, _) | EnumDeclaration(name, _, _) | EntityImport(name, _) => [name]
    Erased(names, _) => names
    NamespaceDeclaration(name, _, _) => if instantiated(statement) { [name] } else { [] }
    Declaration(binding, declarators) => if binding != .Var {
      collect { for declarator in declarators { yield @pattern_names(declarator.target) } }
    } else {
      []
    }
    else => []
  }
}

## Whether a statement declares a name that a type of the same name may merge with: an ambient variable, function, class or namespace, or an import alias.
export pure ambient_declaration(kind: Kind) -> Bool {
  match kind {
    AmbientVariable(_, _, _) | .Ambient(_) | .AmbientTyped(_, _, _) | .AmbientLiteral(_, _, _) | .AmbientInitializer(_, _) | .AmbientClass(_) | .AmbientNamespace(_) | .Declare(_) | .ImportEquals(_) => true
    else => false
  }
}

## Whether an ambient declaration names a value rather than only a type.
export pure ambient_value(kind: Kind) -> Bool {
  match kind {
    AmbientNamespace(space) => {
      for stmt in space.body { return true when ambient_value(stmt.kind) }
      false
    }
    ImportEquals(_) => false
    else => ambient_declaration(kind)
  }
}

## The name a statement declares as a local function, or none.
export pure declared_functions(statement: FunctionStatement) -> List[Str] {
  match statement {
    Exported(inner) | Prefixed(_, inner) => declared_functions(inner)
    LocalFunction(function) => [function.name]
    else => []
  }
}

## Names bound by var declarations in these statements and their nested blocks, excluding nested functions.
export pure hoisted_vars(statements: List[FunctionStatement]) -> List[Str] {
  collect {
    for statement in statements {
      match statement {
        Exported(inner) | Prefixed(_, inner) => { yield @hoisted_vars([inner]) }
        Declaration(binding, declarators) => {
          if binding == .Var {
            for declarator in declarators { yield @pattern_names(declarator.target) }
          }
        }
        Conditional(_, body) => { yield @hoisted_vars(body.statements) }
        IfElse(_, consequent, alternative) => {
          yield @hoisted_vars(consequent.statements)
          yield @hoisted_vars(alternative.statements)
        }
        Switch(_, body) => { yield @hoisted_vars(body) }
        NestedBlock(body) => { yield @hoisted_vars(body.statements) }
        Labeled(_, body) => { yield @hoisted_vars(body) }
        While(_, body) | DoWhile(body, _) | With(_, body) => { yield @hoisted_vars(body.statements) }
        ForLoop(init, _, _, body) => {
          if let clause = init {
            if let .InitDeclaration(binding, declarators) = clause {
              if binding == .Var {
                for declarator in declarators { yield @pattern_names(declarator.target) }
              }
            }
          }
          yield @hoisted_vars(body.statements)
        }
        ForEach(_, target, _, body) => {
          if let .Declared(binding, declarators) = target {
            if binding == .Var { for declarator in declarators { yield @pattern_names(declarator.target) } }
          }
          yield @hoisted_vars(body.statements)
        }
        Try(body, handler, cleanup) => {
          yield @hoisted_vars(body.statements)
          if let clause = handler { yield @hoisted_vars(clause.body.statements) }
          if let tail = cleanup { yield @hoisted_vars(tail.statements) }
        }
        else => {}
      }
    }
  }
}

## Whether a file name is a declaration file's, including one for another extension such as file.d.css.ts.
export pure declaration_file(name: Str) -> Bool {
  if name.ends_with(".d.ts") or name.ends_with(".d.mts") or name.ends_with(".d.cts") { return true }
  return false unless name.ends_with(".ts")
  # ".d." inside the last path segment, found by bytes so no split list or segment slice is built.
  var start = name.byte_len()
  while start > 0 and name.byte_at(start - 1) != 47 { start -= 1 }
  var at = start
  while at + 2 < name.byte_len() {
    return true when name.byte_at(at) == 46 and name.byte_at(at + 1) == 100 and name.byte_at(at + 2) == 46
    at += 1
  }
  false
}

pure identifier_byte(byte: Int) -> Bool {
  byte >= 128 or (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte in [36, 95]
}

pure keyword_at(text: Str, at: Int, word: Str) -> Bool {
  var offset = 0
  while offset < word.byte_len() {
    return false when text.byte_at(at + offset) != word.byte_at(offset)
    offset += 1
  }
  !identifier_byte(text.byte_at(at + offset) ?? -1)
}

## Whether any statement of a source is an import or an export.
export pure has_module_syntax(text: Str, statements: List[Statement]) -> Bool {
  for stmt in statements {
    match stmt.kind {
      ClassDeclared(declaration) => { return true when declaration.exported }
      NamespaceExport => { continue }
      TypeOnly(clause) => {
        return true when keyword_at(text, stmt.span.start, "export")
        continue when clause == .NamedImport and stmt.specifier == "" and keyword_at(text, stmt.span.start + 7, "type")
        return true when keyword_at(text, stmt.span.start, "import")
      }
      ModuleStatement(_, _) => { return true when keyword_at(text, stmt.span.start, "export") }
      else => {
        return true when keyword_at(text, stmt.span.start, "export")
        return true when keyword_at(text, stmt.span.start, "import")
      }
    }
  }
  false
}

## Names bound by a pattern in source order, including rest targets.
export pure pattern_names(pattern: Pattern) -> List[Str] {
  match pattern {
    NamePattern(name) => [plain_name(name)]
    ObjectPattern(properties, _) => collect { for property in properties { yield @pattern_names(property.target) } }
    ArrayPattern(elements, _) => collect {
      for element in elements {
        if let target = element.target { yield @pattern_names(target) }
      }
    }
  }
}

## One immutable value declaration with its scope chain and const initializer information. Kind is one of const, function, class, enum, namespace or import.
export type ImmutableDeclaration = {name: Str, kind: Str, scopes: List[Int], annotation: SignatureType?, initializer: ValueExpression?}

## An assignment or update target identifier with its scope chain and whether it sits inside a function.
export type AssignSite = {span: Span, name: Str, scopes: List[Int], nested: Bool = false}

## A comparison expression with its left operand start, operands and scope chain.
export type CompareSite = {span: Span, left: ValueExpression, right: ValueExpression, scopes: List[Int]}

## An identifier read in a value position with its scope chain and whether it sits inside a function.
export type ValueRefSite = {span: Span, name: Str, scopes: List[Int], nested: Bool, param: Bool = false, shorthand: Bool = false}

## A type name reference with its span; argument_count is the number of written type arguments, or -1 when the reference writes no argument list.
export type TypeRefSite = {span: Span, name: Str, param: Bool = false, argument_count: Int = -1}

## A comma expression's left operand with its span and scope chain.
export type CommaSite = {span: Span, left: ValueExpression, scopes: List[Int]}

## A block-scoped value declaration name with its span, scope chain and kind: let, const, class or function.
export type ValueDeclSite = {span: Span, name: Str, scopes: List[Int], kind: Str}

## A type-space declaration name with its span, scope chain and kind: type, interface, class or enum.
export type TypeDeclSite = {span: Span, name: Str, kind: Str, scopes: List[Int]}

## A delete expression over a named property with its operand span and scope chain.
export type DeleteSite = {span: Span, base: ValueExpression, property: Str, scopes: List[Int]}

## A return or yield statement in a function with a declared return annotation; a returned value keeps its expression, scope chain and enclosing class member context.
export type ReturnSite = {span: Span, owner: Int, annotation: SignatureType?, generator: Bool, kind: Str, value: ValueExpression? = null, scopes: List[Int] = [], class_owner: Int = -1, member_static: Bool = false}

## A function with a declared return annotation and its body start.
export type FunctionSite = {span: Span, body_start: Int, result: SignatureType}

## A class field without a type annotation or initializer.
export type FieldSite = {span: Span, name: Str}

## An exported variable declaration or class method parameter with no type annotation or initializer.
export type ImplicitAnySite = {span: Span, name: Str, kind: Str}

## A break or continue statement that would jump across a function boundary.
export type JumpSite = {span: Span}

## A const enum member initializer that is not a constant expression.
export type ConstEnumSite = {span: Span}

## A named class member with its kind and containing class start.
export type MemberSite = {span: Span, name: Str, kind: Str, static: Bool, owner: Int}

## One member a class declaration declares, named as written: fields, methods, accessors, constructor parameter properties and private `#` names.
export type ClassMemberName = {name: Str, static: Bool}

## A class declaration's name, written base text, type parameter names and declared member names for entry member lookup.
export type ClassSite = {start: Int, name: Str, base: Str, base_text: Str, type_parameters: List[Str], members: List[ClassMemberName], fields: List[ClassFieldType] = []}

## A class field with a written type annotation: its name, whether it is static and its declared type.
export type ClassFieldType = {name: Str, static: Bool, target: SignatureType, parameters: List[Str]}

## A class member with an `override` modifier: the member name's span, the class start, the member name and whether static.
export type OverrideSite = {span: Span, owner: Int, name: Str, static: Bool}

## A get accessor's name span and body start, for the must-return-a-value check.
export type AccessorSite = {span: Span, body_start: Int}

## A `this.<member>` or `super.<member>` property access inside a class member, with the class start and whether the member context is static.
export type MemberAccessSite = {span: Span, owner: Int, static: Bool, from_super: Bool, member: Str}

## A `name.member` property access on a plain identifier other than `this` and `super`, with the scope chain where it is written.
export type NameMemberSite = {span: Span, name: Str, member: Str, scopes: List[Int]}

## A destructuring pattern assigned from an object literal whose shape is known at parse time.
export type LiteralPatternSite = {pattern: Pattern, shape: SignatureType}

## A `this.<field>.<member>` property access inside a class member, with the class start, the field name and whether the member context is static.
export type MemberChainSite = {span: Span, owner: Int, static: Bool, field: Str, member: Str}

## A `base[index]` or `base?.[index]` element access expression with the receiver expression and its span, the index expression and its span, and the lexical scope chain.
export type IndexedAccessSite = {receiver_span: Span, receiver: ValueExpression, index_span: Span, index: ValueExpression, scopes: List[Int]}

## One JSX attribute on an opening element: the name span, whether it is a spread, its value kind (none, string, expression, element or spread), the string spelling for a string value and the value expression for the other kinds.
export type JsxAttributeSite = {spread: Bool, name: Str, name_span: Span, kind: Str, text: Str, expression: ValueExpression?}

## One JSX opening element recorded for entry attribute checking: the `<` offset, the tag name span, whether the tag names an intrinsic element, its attributes, its child count and the lexical scope chain of the element.
export type JsxElementSite = {open: Int, name_start: Int, name_end: Int, name: Str, intrinsic: Bool, attributes: List[JsxAttributeSite], children: Int, scopes: List[Int]}

## An interface template declared in an ambient namespace, with the namespace path from the declaration and its name.
export type AmbientTemplateSite = {path: List[Str], name: Str, template: InterfaceTemplate}

## A type alias declared in an ambient namespace, with the namespace path from the declaration and its name.
export type AmbientAliasSite = {path: List[Str], name: Str, alias: AliasDeclaration}
## A destructuring declaration or parameter with an array pattern, its written array-pattern openers in parse order, and the annotation or initializer that types it.
export type IterableSite = {pattern: Pattern, starts: List[Int], annotation: SignatureType?, initializer: ValueExpression?, scopes: List[Int]}

## A resolution the checker could not model and covered with `any` instead of a verdict: the kind of lookup, the site needing it, and why it was unmodeled.
export type UnresolvedOp = {kind: Str, span: Span, reason: Str}

## An indexed access type `object[index]` whose index is a `keyof` type, with the index expression's span.
export type IndexedTypeSite = {span: Span, object: SignatureType, index: SignatureType}

## An ambient module name pattern holds at most one `*`: a specifier matches when it starts with the text before it and ends with the text after it. A pattern without `*` matches its exact name.
export pure ambient_module_match(pattern: Str, specifier: Str) -> Bool {
  guard let star = pattern.find("*") else { return pattern == specifier }
  let prefix = pattern.byte_slice(0, star)
  let suffix = pattern.byte_slice(star + 1, pattern.byte_len() - star - 1)
  return false when "*" in suffix
  return false unless specifier.starts_with(prefix) and specifier.ends_with(suffix)
  specifier.byte_len() >= prefix.byte_len() + suffix.byte_len()
}

pure hex_digit(text: Str, at: Int) -> Int? {
  let byte = text.byte_at(at) ?? -1
  return byte - 48 when byte >= 48 and byte <= 57
  return byte - 55 when byte >= 65 and byte <= 70
  return byte - 87 when byte >= 97 and byte <= 102
  null
}

pure hex4(value: Int) -> Str {
  let alphabet = "0123456789abcdef"
  var text = ""
  var left = value
  for _ in range(4) {
    text = alphabet.byte_slice(left % 16, 1) + text
    left /= 16
  }
  text
}

pure unicode_scalar(point: Int) -> Str? {
  return null when point < 0 or point > 1114111
  let encoded = if point > 65535 {
    let rest = point - 65536
    "\\u" + hex4(55296 + rest / 1024) + "\\u" + hex4(56320 + rest % 1024)
  } else {
    "\\u" + hex4(point)
  }
  guard let decoded = json.decode("\"" + encoded + "\"") else { return null }
  guard let scalar = decoded.require(Str) else { return null }
  scalar
}

## An identifier written with Unicode escapes keeps the written spelling; plain_name decodes it to the name the program uses.
export pure plain_name(written: Str) -> Str {
  return written unless "\\" in written
  var out = ""
  let limit = written.byte_len()
  var at = 0
  var part = 0
  while at < limit {
    let byte = written.byte_at(at) ?? -1
    if byte != 92 { at += 1; continue }
    out += written.byte_slice(part, at - part)
    return written when (written.byte_at(at + 1) ?? -1) != 117
    var index = at + 2
    var point = 0
    if index < limit and (written.byte_at(index) ?? -1) == 123 {
      index += 1
      var digits = 0
      while index < limit and (written.byte_at(index) ?? -1) != 125 {
        guard let digit = hex_digit(written, index) else { return written }
        point = point * 16 + digit
        digits += 1
        return written when digits > 6 or point > 1114111
        index += 1
      }
      return written when digits == 0 or index >= limit
      index += 1
    } else {
      return written when index + 4 > limit
      for step in range(4) {
        guard let digit = hex_digit(written, index + step) else { return written }
        point = point * 16 + digit
      }
      index += 4
    }
    guard let scalar = unicode_scalar(point) else { return written }
    out += scalar
    at = index
    part = index
  }
  out + written.byte_slice(part, limit - part)
}
