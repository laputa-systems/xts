Prefix: XTS
Next: 9

### XTS-4 · P3 · Valid statements and expressions that the operator and loop parser rejects

- **Area:** Parser
- **Where:** src/parser/parser.xsh head_kind, for_statement, call_or_write, expression; verified on 47c8b5b
- **Problem:** Six valid forms are rejected as Unsupported syntax. (1) `for (let of = 0; of < 3; of++) {}` fails because head_kind reads the binding named `of` as the for-of keyword. (2) `for (k in f(), o) {}` fails because the for-in source is parsed with expression, not sequence. (3) A comma expression is rejected in while and do-while conditions and in a return value, although for heads accept it. (4) `(a) = 1` fails because the assignment target check does not unwrap parentheses, although `(a)++` and `(a as any)++` parse. (5) An expression statement that is not a call, assignment, update or delete, such as `a;`, `x + 1;` or `a?.b;`, is rejected. (6) A comma expression in a switch head or case label, such as `switch (f(), a) {}`, is rejected at the comma. Each fails closed, so no wrong output results, but valid code cannot compile.
- **Recommendation:** Make head_kind read `of` as the keyword only after a binding, parse the for-in source with sequence, route while, do, return, switch and case expressions through sequence (tsc adds TS2695 when a left operand has no side effect), unwrap parentheses and assertions in the assignment target check, and accept any expression as a statement through the existing Evaluate form. Compare each against Microsoft 7.1.2 and add the cases to tests/operators.xsh.
- **Fix with:** none
- **Effort:** M

### XTS-5 · P3 · Class forms the class parser leaves Unsupported or unchecked

- **Area:** Parser
- **Where:** src/parser/parser.xsh class_declaration, class_heritage, binding_parameters; verified on the classes slice
- **Problem:** Valid class forms are rejected as Unsupported syntax: parameter properties (`constructor(private x: number)`), private names (`#x` and `this.#x`), `async` and generator methods, `abstract` classes and members, `accessor` fields, static blocks, `declare` on a method, several base classes or an `extends` clause after `implements`, class expressions, and class declarations inside a function body. Tsc diagnostics that need a binder or a checker are not reported, so these classes parse and emit although tsc rejects them: TS2300 duplicate class and member names, TS2564 uninitialised properties, TS4113 an `override` the base class lacks, TS2749 and TS2304 unresolved heritage names, TS17011 and TS2376 `super` ordering rules beyond TS17009 and TS2377 (a `this` read inside the arguments of the first `super(...)` call is not flagged). The independent review of the class parser, checked against tsc 7.1.2, adds: a constructor overload without an implementation reports TS2391 where tsc reports TS2390 at the constructor; `m(): void; "m"() {}` raises a false TS2389 because the quoted name is not compared with the written one; an overload group that mixes optional and required signatures (`m(): void; m?() {}`) is not reported as TS2386; decorators (`@d m() {}`) get a false TS1068 where tsc accepts them, and index signatures (`[k: string]: number`) are Unsupported without a construct name; a quoted `'constructor'() {}` prints as written where tsc prints `constructor() {}`; a class mixed with top-level `let` or `const` declarations fails emit, which predates the class parser. Checker grammar diagnostics still missing: TS1039 (`declare x = 1`), TS1024 (`readonly m() {}`), TS1263 (`x!: number = 1`), TS1052 (`set x(v = 1)`), TS2466 (`super` in a computed key), TS2699 (`static prototype = 1`), TS2662 (`x = arguments`), and the flow-sensitive form of TS17009 (`this` after a `super()` that is only conditionally reached).
- **Recommendation:** Add parameter properties first, as constructor assignments after `super(...)`, then private names with the tsc diagnostics that follow them, then async and generator methods when the function forms gain them, then abstract classes. Leave the checker diagnostics to the binder and checker lanes.
- **Fix with:** none
- **Effort:** L

### XTS-6 · P3 · Destructuring assignment is Unsupported

- **Area:** Parser
- **Where:** src/parser/parser.xsh expression (assignment branch), for_statement; verified against tsc 7.1.2
- **Problem:** `[a, b] = [b, a]`, `({ a, b } = o)` and `for ([a, b] of pairs)` stop at the `=` or the for head as Unsupported syntax. Tier 1 repositories use none of them today, so this waits behind work with consumers. Reference behaviour from tsc 7.1.2, strict, target esnext: every target form is accepted when it is a name, a property access or an index, with or without a default, holes, nested patterns, string and numeric keys, `(x)`, `x!` and `x as any`; the emit is the source pattern. Errors by code and start: TS2364 at an element that is not a target (`[x, 1]`, `[f()]`, `[this]`, `[a + b]`, `({ x: 1 })`) and at the whole pattern for a compound or logical operator (`[x] += c`, `[x] ||= c`, `({ x }) = o`), TS2779 for `[x?.y]`, TS2462 at the `...` of a rest that is not last (`[x, ...y, z]`, `({ ...x, y })`), TS1186 at the `=` of `[...x = 1]`, TS1013 at the trailing comma after a rest, TS1312 at the `=` of `({ x = 1 })` outside a pattern, TS2491 for a pattern in `for...in` and TS2487 for `for ([x] = c of d)`. `[eval] = c` is TS2630 and `[arguments] = c` is TS2304.
- **Recommendation:** Spread now parses array and object literals with their elements in source order, so a cover grammar is practical: parse the literal, then convert it to a pattern when `=` follows, after adding holes and shorthand defaults (`{ a = 1 }`, TS1312 otherwise) to the literal parser. The alternative is a speculative pattern parse at `[` and `{` with a cursor flag that stops nested retries, which avoids touching the literal grammar but costs a second parse of every all-name literal. Either way add a pattern leaf for property and index targets, a pattern-assignment expression and a for-head pattern target, and collect every invalid element for TS2364.
- **Fix with:** none
- **Effort:** M

### XTS-7 · P3 · An exported function whose body starts with an assignment is rejected unless it is a setter

- **Area:** Parser, linker
- **Where:** src/parser/parser.xsh parse (the exported function branch and setter_operation), tests/modules.xsh; verified on ee585c0
- **Problem:** A body that starts with `name = ...`, `name += ...` or `name -= ...` is read as an ExportSetter. Any other shape is rejected as Unsupported instead of parsing as a function: `export function f(a: any) { a = 1 }`, a body of two parameters, a right side that is not a decimal integer, or more than one statement. Only the first statement matters; `g(); a = 1` parses.
- **Recommendation:** Fall through to the general function block when the setter shape does not fit. The setter rows in tests/modules.xsh assert that these shapes fail to parse as the linker's fail-closed contract, so the change must come with a bundle test showing that a general function body which writes an exported binding links with the binding renamed, and with the rows rewritten as linker-level expectations. Not self-contained, so not done with spread.
- **Fix with:** none
- **Effort:** M

### XTS-8 · P4 · Literal and argument forms that spread leaves unsupported or different from tsc

- **Area:** Parser, printer
- **Where:** src/parser/parser.xsh expression, list_end, spread_operand; verified on the spread slice
- **Problem:** (1) Array holes (`[1, , 2]`, `[...a, , b]`) are Unsupported where tsc accepts them. (2) Trailing commas in array and object literals are dropped on emit where tsc keeps them (`[...a,]`, `{ ...a, }`); the runtime meaning is unchanged. (3) `(...a)` that is not an arrow header reports TS1109 at the dots where tsc reports TS1005 `'=>' expected.` after the parenthesis. (4) A missing operand reports TS1109 only after `...`, at a stray `.` and in a switch case; `[...a = ]`, `[...(]` and `a + ;` stay Unsupported where tsc reports TS1109. (5) A leftover token after an element of a list that has no spread stays Unsupported where tsc reports TS1005 `',' expected.`, because object accessors, quoted and computed method names are valid TypeScript that XTS does not parse. (6) `g(...a) ...b;` reports Unsupported where tsc reports TS1005 at the second spread. (7) An object spread is stored as an element with an empty name, which will collide with `{ "": 1 }` once quoted keys are stored unquoted. (8) Numeric literal types other than decimal integers (`type A = 0x10`, `1.5`) are Unsupported. A numeric literal with separators that tsc prints as a decimal value (hexadecimal, binary, octal, fractions, exponents, more than 15 digits) and a hexadecimal, binary or octal bigint fail closed at emit; `1 .toString()` (tsc prints `1..toString()`) and a token directly after a hexadecimal literal (`0x1g`, TS1005 in tsc) are Unsupported.
- **Recommendation:** Give the object spread its own element variant before quoted keys land. Add holes as an omitted-item variant, keep trailing-comma presence in the literal node if token-identical emit matters, then widen the TS1109 and TS1005 reports once object accessors and computed keys parse.
- **Fix with:** none
- **Effort:** S
