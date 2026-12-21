Prefix: XTS
Next: 5

### XTS-4 · P3 · Valid statements and expressions that the operator and loop parser rejects

- **Area:** Parser
- **Where:** src/parser/parser.xsh head_kind, for_statement, call_or_write, expression; verified on 47c8b5b
- **Problem:** Six valid forms are rejected as Unsupported syntax. (1) `for (let of = 0; of < 3; of++) {}` fails because head_kind reads the binding named `of` as the for-of keyword. (2) `for (k in f(), o) {}` fails because the for-in source is parsed with expression, not sequence. (3) A comma expression is rejected in while and do-while conditions and in a return value, although for heads accept it. (4) `(a) = 1` fails because the assignment target check does not unwrap parentheses, although `(a)++` and `(a as any)++` parse. (5) An expression statement that is not a call, assignment, update or delete, such as `a;`, `x + 1;` or `a?.b;`, is rejected. (6) A comma expression in a switch head or case label, such as `switch (f(), a) {}`, is rejected at the comma. Each fails closed, so no wrong output results, but valid code cannot compile.
- **Recommendation:** Make head_kind read `of` as the keyword only after a binding, parse the for-in source with sequence, route while, do, return, switch and case expressions through sequence (tsc adds TS2695 when a left operand has no side effect), unwrap parentheses and assertions in the assignment target check, and accept any expression as a statement through the existing Evaluate form. Compare each against Microsoft 7.1.2 and add the cases to tests/operators.xsh.
- **Fix with:** none
- **Effort:** M

