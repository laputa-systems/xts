Prefix: XTS
Next: 5

### XTS-3 · P3 · Import elision keeps imports that tsc drops after var hoisting, including in loops

- **Area:** Emit
- **Where:** src/emit/printer.xsh block_names and function_names; tests/frontend.xsh; tests/operators.xsh
- **Problem:** `import { a } from "./x"; export function f(c: boolean) { if (c) { var a = 1 } return a }` prints the import, although the only reference is the hoisted local var. block_names subtracts only the names its body declares at the top level, not vars hoisted out of nested if, try and loop statements, so the shadowed reference counts as a use of the import. The same holds for a var in a for, for-of or for-in head, in a while or do body, and in a for-in nested in a for (each verified to keep the import on 47c8b5b). When the imported name is a type-only export, the emitted module fails at link time with "does not provide an export named 'x'". tsc elides the import, so the emitted module graph, its side effects and its link behavior differ.
- **Recommendation:** Subtract hoisted vars (model.hoisted_vars, which already recurses into if, try and the loop forms) as well as top-level declarations in block_names, and check parameters and catch bindings the same way. Compare the kept import set with Microsoft 7.1.2 emit on the shadowing cases (var in nested if or try, in for, for-of, for-in, while and do, catch parameter, parameter, local function) and add them to tests/frontend.xsh and tests/operators.xsh. Include one case with a type-only export that must link.
- **Fix with:** none
- **Effort:** M

### XTS-4 · P3 · Valid statements and expressions that the operator and loop parser rejects

- **Area:** Parser
- **Where:** src/parser/parser.xsh head_kind, for_statement, call_or_write, expression; verified on 47c8b5b
- **Problem:** Six valid forms are rejected as Unsupported syntax. (1) `for (let of = 0; of < 3; of++) {}` fails because head_kind reads the binding named `of` as the for-of keyword. (2) `for (k in f(), o) {}` fails because the for-in source is parsed with expression, not sequence. (3) A comma expression is rejected in while and do-while conditions and in a return value, although for heads accept it. (4) `(a) = 1` fails because the assignment target check does not unwrap parentheses, although `(a)++` and `(a as any)++` parse. (5) An expression statement that is not a call, assignment, update or delete, such as `a;`, `x + 1;` or `a?.b;`, is rejected. (6) A comma expression in a switch head or case label, such as `switch (f(), a) {}`, is rejected at the comma. Each fails closed, so no wrong output results, but valid code cannot compile.
- **Recommendation:** Make head_kind read `of` as the keyword only after a binding, parse the for-in source with sequence, route while, do, return, switch and case expressions through sequence (tsc adds TS2695 when a left operand has no side effect), unwrap parentheses and assertions in the assignment target check, and accept any expression as a statement through the existing Evaluate form. Compare each against Microsoft 7.1.2 and add the cases to tests/operators.xsh.
- **Fix with:** none
- **Effort:** M

