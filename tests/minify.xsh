use src.build.minify
use src.project.library
use src.project.linking

assert minify.compact("const a = 1;\nconst b = a + 2;") == "const a=1;const b=a+2;"
assert minify.compact("const a = 1; // note\nconst b = 2; /* x */") == "const a=1;const b=2;"
assert minify.compact("const s = 'a // b';") == "const s='a // b';"
assert minify.compact("const t = `a\n b`;") == "const t=`a\n b`;"
assert minify.compact("const r = /a\\/b/g; const d = x / y / z;") == "const r=/a\\/b/g;const d=x/y/z;"
assert minify.compact("a + +b;") == "a+ +b;"
assert minify.compact("a - -b;") == "a- -b;"
assert minify.compact("let x = 1 .toString();") == "let x=1 .toString();"
assert minify.compact("x ? .5 : 1;") == "x? .5:1;"
assert minify.compact("x?.y;") == "x?.y;"
assert minify.compact("function f() {\nreturn\nx;\n}") == "function f(){return\nx}"
assert minify.compact("const a = 1; /* open") == "const a = 1; /* open"
assert minify.compact("'abc") == "'abc"

assert minify.minify("const alpha = 1;\nfunction f(beta) {\nconst gamma = alpha + beta;\nreturn gamma;\n}\nf(2);") == "const alpha=1;function f(a){const b=alpha+a;return b}f(2);"
assert minify.minify("function f() {\nlet x = 1;\n{\nlet x = 2;\nlog(x);\n}\nreturn x;\n}") == "function f(){let a=1;{let b=2;log(b);}return a}"
assert minify.minify("function f() {\ng(x);\nlet x = 1;\n}") == "function f(){g(a);let a=1}"
assert minify.minify("function f(y) {\ng(x);\nif (y) {\nvar x = 1;\n}\n}") == "function f(a){g(b);if(a){var b=1}}"
assert minify.minify("function f() {\nconst count = 1;\nreturn { count };\n}") == "function f(){const a=1;return{count:a};}"
assert minify.minify("function f(o) {\nconst { a, b: c } = o;\nreturn a + c;\n}") == "function f(a){const{a:b,b:c}=a;return b+c}"
assert minify.minify("function g() {\nconst h = () => 1;\nreturn h();\n}") == "function g(){const h=()=>1;return h();}"
assert minify.minify("function g() {\nlet h = 1;\nh = () => 2;\nreturn h();\n}") == "function g(){let h=1;h=()=>2;return h();}"
assert minify.minify("function g() {\nvar x = 1;\nreturn eval('x');\n}") == "function g(){var x=1;return eval('x');}"
assert minify.minify("function g(o) {\nwith (o) {\nreturn x;\n}\n}") == "function g(o){with(o){return x}}"
assert minify.minify("function g() {\nvar x = 1;\nreturn Function('return 1')();\n}") == "function g(){var x=1;return Function('return 1')();}"
assert minify.minify("function g() {\nreturn arguments.length;\n}") == "function g(){return arguments.length}"
assert minify.minify("const helper = 1;\nexport const value = helper;\nexport function f(x) {\nreturn x + helper;\n}\n") == "const helper=1;export const value=helper;export function f(a){return a+helper}"
assert minify.minify("function g() {\nclass K {\nm(v) {\nreturn v + 1;\n}\n}\nreturn new K();\n}") == "function g(){class K{m(a){return a+1}}return new K();}"
assert minify.minify("function g(items) {\nfor (const item of items) {\nlog(item);\n}\n}") == "function g(a){for(const b of a){log(b);}}"
assert minify.minify("function g() {\ntry {\nh();\n} catch (err) {\nreturn err;\n}\n}") == "function g(){try{h();}catch(a){return a}}"
assert minify.minify(r"""function g(name) {
return `hi ${name}
!`;
}""") == r"""function g(a){return`hi ${a}
!`}"""
assert minify.minify("function g(v) {\nreturn { m() { return v; }, get p() { return v; } };\n}") == "function g(a){return{m(){return a},get p(){return a}};}"
assert minify.minify("function f() {\nvar x = 1;\nvar x = 2;\nreturn x;\n}") == "function f(){var a=1;var a=2;return a}"
assert minify.minify("function f(x) {\nvar x = 1;\nreturn x;\n}") == "function f(a){var a=1;return a}"
assert minify.minify("function f() {\nvar g = 1;\nfunction g() {}\nreturn g;\n}") == "function f(){var g=1;function g(){}return g}"
assert minify.minify("function g(p) {\nreturn p?.x ?? p.y;\n}") == "function g(a){return a?.x??a.y}"
assert minify.minify("'not js at all ") == "'not js at all "
assert minify.minify(r"""function g(name) {
return `removed with ${name}`;
}""") == r"""function g(a){return`removed with ${a}`}"""
assert minify.minify("function g() {\nconst text = 'with eval Function';\nreturn text;\n}") == "function g(){const a='with eval Function';return a}"

let out = library.transpile({"src/a.ts": "export function f(input: number) {\nconst doubled = input * 2;\nreturn doubled;\n}\n"}, ["src/a.ts"], minify: true)
assert out.diagnostics.is_empty()
assert out.units[0].output.code == "export function f(a){const b=a*2;return b}", out.units[0].output.code
assert out.units[0].output.mappings == ""

const files: Map[Str] = {"src/index.ts": "import { helper } from './helper';\nexport function run(input: number) {\nconst total = helper(input);\nreturn total;\n}\n", "src/helper.ts": "export function helper(value: number) {\nreturn value + 1;\n}\n"}
let plain = library.bundle(linking.discover(files, "src/index.ts"), "src/index.ts", .Esm)
let small = library.bundle(linking.discover(files, "src/index.ts"), "src/index.ts", .Esm, "./", true)
assert plain.diagnostics.is_empty() and small.diagnostics.is_empty()
assert small.units[0].output.code.byte_len() < plain.units[0].output.code.byte_len()
assert "\n" not in small.units[0].output.code
const wrapped_files: Map[Str] = {"src/index.ts": "import { helper } from './helper';\nconsole.log(helper(2));\nexport {};\n", "src/helper.ts": "export function helper(value: number) {\nconst answer = value + 1;\nreturn answer;\n}\n"}
let wrapped_plain = library.bundle(linking.discover(wrapped_files, "src/index.ts"), "src/index.ts", .Iife)
let wrapped_small = library.bundle(linking.discover(wrapped_files, "src/index.ts"), "src/index.ts", .Iife, "./", true)
assert wrapped_plain.diagnostics.is_empty() and wrapped_small.diagnostics.is_empty()
assert wrapped_small.units[0].output.code.byte_len() < wrapped_plain.units[0].output.code.byte_len()
assert wrapped_small.units[0].output.code.starts_with("(()=>{") and wrapped_small.units[0].output.code.ends_with("})();")
print "minify tests pass"
