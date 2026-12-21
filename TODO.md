Prefix: XTS
Next: 4
### XTS-1 · P2 · A catch pattern name is accepted as a var in its block

- **Area:** Frontend parser
- **Where:** src/parser/parser.xsh function_block, try/catch in function_statement; tests/frontend.xsh
- **Problem:** `try { g() } catch ({ a }) { var a = 1 }` parses with no diagnostic and emits JavaScript that node and Bun reject with "a has already been declared". The Annex B exemption for a var named like the catch parameter covers only a plain identifier parameter. The same holds for a function declaration in the block and for a var nested in an if.
- **Recommendation:** Pass whether the catch parameter is a pattern to function_block and report the redeclaration Unsupported for vars and functions that reuse its bound names. Cover object, array and nested patterns, and the allowed forms (plain identifier, different name, var outside the catch).
- **Fix with:** none
- **Effort:** S

### XTS-3 · P3 · Import elision keeps imports that tsc drops after var hoisting

- **Area:** Emit
- **Where:** src/emit/printer.xsh block_names and function_names; tests/frontend.xsh
- **Problem:** `import { a } from "./x"; export function f(c: boolean) { if (c) { var a = 1 } return a }` prints the import, although the only reference is the hoisted local var. block_names subtracts only the names its body declares at the top level, not vars hoisted out of nested if and try statements, so the shadowed reference counts as a use of the import. tsc elides it, so the emitted module graph and its side effects differ.
- **Recommendation:** Subtract hoisted vars (model.hoisted_vars) as well as top-level declarations in block_names, and check parameters and catch bindings the same way. Compare the kept import set with Microsoft 7.1.2 emit on the shadowing cases (var in nested if or try, catch parameter, parameter, local function) and add them to tests/frontend.xsh.
- **Fix with:** none
- **Effort:** M

### XTS-2 · P4 · TS1214 in strict_name is unreachable

- **Area:** Frontend parser
- **Where:** src/parser/parser.xsh strict_name and reserved_words; docs/roadmap.md status paragraph
- **Problem:** strict_name reports TS1214 for implements, interface, package, private, protected, public, static and yield, but name_token rejects those words through reserved_words first, so a binding such as `let static = 1` is `Unsupported syntax` and the TS1214 branch never runs. The roadmap lists TS1214 among the codes that follow Microsoft.
- **Recommendation:** Remove the dead branch and the roadmap entry, and assert that these words give the generic diagnostic. Report TS1214 only when a binder lane accepts these names in sloppy contexts and reports them in strict ones.
- **Fix with:** none
- **Effort:** S

