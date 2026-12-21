Prefix: XTS
Next: 4

### XTS-3 · P3 · Import elision keeps imports that tsc drops after var hoisting

- **Area:** Emit
- **Where:** src/emit/printer.xsh block_names and function_names; tests/frontend.xsh
- **Problem:** `import { a } from "./x"; export function f(c: boolean) { if (c) { var a = 1 } return a }` prints the import, although the only reference is the hoisted local var. block_names subtracts only the names its body declares at the top level, not vars hoisted out of nested if and try statements, so the shadowed reference counts as a use of the import. tsc elides it, so the emitted module graph and its side effects differ.
- **Recommendation:** Subtract hoisted vars (model.hoisted_vars) as well as top-level declarations in block_names, and check parameters and catch bindings the same way. Compare the kept import set with Microsoft 7.1.2 emit on the shadowing cases (var in nested if or try, catch parameter, parameter, local function) and add them to tests/frontend.xsh.
- **Fix with:** none
- **Effort:** M

