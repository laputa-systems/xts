##! Compare what a bundle prints with what its modules print one by one under Node, for modules that share top-level names.
type Project = {name: Str, files: Map[Str], links: Bool}

const projects = [
  Project(name: "the entry and a module declare one name", files: {"src/index.ts": "import { a } from './a';\nconst x = 5;\nconsole.log(x, a());", "src/a.ts": "const x = 1;\nexport function a() { return x; }"}, links: true),
  Project(name: "an unused export has the name of a const of the entry", files: {"src/index.ts": "import { a } from './a';\nconst x = 5;\nconsole.log(x, a());", "src/a.ts": "export const x = 1;\nexport function a() { return x; }"}, links: true),
  Project(name: "the entry reads the export of its own name as another", files: {"src/index.ts": "import { x as y } from './a';\nconst x = 5;\nconsole.log(x, y);", "src/a.ts": "export const x = 1;"}, links: true),
  Project(name: "two modules export one name", files: {"src/index.ts": "import { x as p } from './a';\nimport { x as q } from './b';\nconsole.log(p, q);", "src/a.ts": "export const x = 'a';", "src/b.ts": "export const x = 'b';"}, links: true),
  Project(name: "two modules export one name and the entry keeps one", files: {"src/index.ts": "import { x } from './a';\nimport { x as q } from './b';\nconsole.log(x, q);", "src/a.ts": "export const x = 'a';", "src/b.ts": "export const x = 'b';"}, links: true),
  Project(name: "a module between keeps the name of the export it reads", files: {"src/index.ts": "import { m } from './mid';\nconst x = 5;\nconsole.log(x, m());", "src/mid.ts": "import { x } from './a';\nexport const m = () => x;", "src/a.ts": "export const x = 'a';"}, links: true),
  Project(name: "a free name of the entry is private to a module", files: {"src/index.ts": "import { a } from './a';\nconsole.log(typeof process, a);", "src/a.ts": "const process = 'mine';\nexport const a = process;"}, links: true),
  Project(name: "a free name of a module is an export of another", files: {"src/index.ts": "import { process } from './a';\nimport { b } from './b';\nconsole.log(process, b);", "src/a.ts": "export const process = 'mine';", "src/b.ts": "export const b = typeof process;"}, links: true),
  Project(name: "a free name of a module is declared by the entry", files: {"src/index.ts": "import { b } from './b';\nconst process = 'mine';\nconsole.log(process, b());", "src/b.ts": "export const b = () => typeof process;"}, links: true),
  Project(name: "a free name nothing declares is still missing", files: {"src/index.ts": "import { a } from './a';\ndeclare const hidden: number;\nlet seen = 'none';\ntry { seen = String(hidden); } catch (error) { seen = (error as Error).name; }\nconsole.log(a, seen);", "src/a.ts": "export const a = 1;\nexport const hidden = 2;"}, links: true),
  Project(name: "a parameter shadows the shared name", files: {"src/index.ts": "import { f } from './a';\nconst x = 5;\nconst g = (x: number) => { { const x = 9; console.log(x); } return x; };\nconsole.log(x, g(7), f(3));", "src/a.ts": "const x = 1;\nexport function f(y: number) { const g = (x: number) => x + y; return [x, g(10)]; }"}, links: true),
  Project(name: "a local has the name a renamed export would take", files: {"src/index.ts": "import { x as y } from './a';\nconst x = 5;\nconst x_1 = 6;\nconst f = (x_2: number) => [x, x_1, x_2, y];\nconsole.log(f(7));", "src/a.ts": "export const x = 1;"}, links: true),
  Project(name: "a shorthand property keeps its key", files: {"src/index.ts": "import { o, x as y } from './a';\nconst x = 5;\nconsole.log(JSON.stringify({ x, y, o }));", "src/a.ts": "export const x = 1;\nexport const o = { x, n: { x } };"}, links: true),
  Project(name: "a shorthand pattern keeps its key", files: {"src/index.ts": "import { first } from './a';\nconst { x } = { x: 5 };\nconsole.log(x, first({ x: 3 }));", "src/a.ts": "const x = 1;\nexport function first(o: { x: number }) { const { x: inner } = o; return [x, inner]; }"}, links: true),
  Project(name: "a member and a label have the shared name", files: {"src/index.ts": "import { a } from './a';\nconst x = { x: 5 };\nx: for (;;) { break x; }\nconsole.log(x.x, a);", "src/a.ts": "class x { x = 1; }\nexport const a = new x().x;"}, links: true),
  Project(name: "a function and a class keep their own names", files: {"src/index.ts": "import { f as g, C as D } from './a';\nfunction f() { return 'entry'; }\nclass C {}\nconsole.log(f(), g(), f.name, g.name, C.name, D.name);", "src/a.ts": "export function f() { return 'a'; }\nexport class C {}"}, links: true),
  Project(name: "the entry exports a name a module declares", files: {"src/index.ts": "import { a } from './a';\nexport const x = 5;\nexport { a as y };\nconsole.log(x, a);", "src/a.ts": "const x = 1;\nexport const a = x;"}, links: true),
  Project(name: "the entry exports the export of its own name", files: {"src/index.ts": "export { x as y } from './a';\nconst x = 5;\nexport { x };\nconsole.log(x);", "src/a.ts": "export const x = 1;"}, links: true),
  Project(name: "a default export and a local of one name", files: {"src/index.ts": "import K from './a';\nclass Klass { v = 1; }\nconsole.log(new K().v, new Klass().v);", "src/a.ts": "export default class Klass { v = 2; }"}, links: true),
  Project(name: "an alias beside a local of the same name", files: {"src/index.ts": "import { out } from './mid';\nconsole.log(out);", "src/mid.ts": "import { a as b } from './m';\nfunction a() { return 'mid'; }\nexport const out = b() + ':' + a();", "src/m.ts": "export function a() { return 'm'; }"}, links: true),
  Project(name: "a module's state changes behind its functions", files: {"src/index.ts": "import { bump, read } from './a';\nlet count = 5;\nbump(); bump(); count++;\nconsole.log(count, read());", "src/a.ts": "let count = 0;\nexport function bump() { count++; }\nexport const read = () => count;"}, links: true),
  Project(name: "an exported binding that changes and nobody reads", files: {"src/index.ts": "import { bump, read } from './a';\nlet count = 5;\nbump();\nconsole.log(count, read());", "src/a.ts": "export let count = 0;\nexport function bump() { count++; }\nexport const read = () => count;"}, links: true),
  Project(name: "modules run in the order of the imports", files: {"src/index.ts": "import './a';\nimport './b';\nconst log = 'entry';\nconsole.log(log);", "src/a.ts": "const log = 'a';\nconsole.log(log);\nexport {};", "src/b.ts": "const log = 'b';\nconsole.log(log);\nexport {};"}, links: true),
  Project(name: "two modules import one binding of a package", files: {"src/index.ts": "import { join, sep } from 'node:path';\nimport { a } from './a';\nconsole.log(join('x', 'y'), sep, a);", "src/a.ts": "import { join, basename } from 'node:path';\nexport const a = basename(join('p', 'q'));"}, links: true),
  Project(name: "two modules import a default and a namespace of a package", files: {"src/index.ts": "import path, { sep } from 'node:path';\nimport * as os from 'node:os';\nimport { a } from './a';\nconsole.log(path.join('x', sep), typeof os.EOL, a);", "src/a.ts": "import path from 'node:path';\nimport * as os from 'node:os';\nexport const a = path.basename('p/q') + typeof os.arch;"}, links: true),
  Project(name: "two modules import a binding named from", files: {"src/index.ts": "import { from } from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nimport { a } from './a';\nconsole.log(from, a);", "src/a.ts": "import { from } from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nexport const a = from + 1;"}, links: true),
  Project(name: "a binding named from beside a shared one", files: {"src/index.ts": "import { w, from, as } from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nimport { a } from './a';\nconsole.log(w, from, as, a);", "src/a.ts": "import { w } from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nexport const a = w + 1;"}, links: true),
  Project(name: "bindings renamed to from and as", files: {"src/index.ts": "import { w as from, from as as } from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nimport { a } from './a';\nconsole.log(from, as, a);", "src/a.ts": "import { w as from } from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nexport const a = from + 1;"}, links: true),
  Project(name: "a default and a namespace named from", files: {"src/index.ts": "import from, { w } from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nimport * as as from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nimport { a } from './a';\nconsole.log(from, w, as.as, a);", "src/a.ts": "import from from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nimport * as as from 'data:text/javascript,export const from = 1, as = 2, w = 3; export default 4; // a from b';\nexport const a = from + as.from;"}, links: true),
  Project(name: "a function assigned beside a module that shares names", files: {"src/index.ts": "import { a } from './a';\nimport { f, patch } from './m';\npatch();\nconsole.log(a, f());", "src/a.ts": "const h = 1;\nexport const a = h;", "src/m.ts": "const h = 2;\nexport function f() { return h; }\nexport function patch() { f = () => 3; }"}, links: true),
  Project(name: "a free name of a module is declared by an entry with exports", files: {"src/index.ts": "import { b } from './b';\nconst process = b;\nexport { process as title };\nexport default function main() { return process; }\nconsole.log(main(), main.name);", "src/b.ts": "export const b = typeof process;"}, links: true),
  Project(name: "a binding that changes is read under another name", files: {"src/index.ts": "import { count as c, bump } from './a';\nconst count = 5;\nbump();\nconsole.log(count, c);", "src/a.ts": "export let count = 0;\nexport function bump() { count++; }"}, links: false),
  Project(name: "a function that is assigned has the name of a local", files: {"src/index.ts": "import { f as g, patch } from './a';\nconst f = 5;\npatch();\nconsole.log(f, g());", "src/a.ts": "export function f() { return 1; }\nexport function patch() { f = () => 2; }"}, links: false),
  Project(name: "different bindings of packages share a name", files: {"src/index.ts": "import { join } from 'node:path';\nimport { a } from './a';\nconsole.log(join('x', 'y'), a);", "src/a.ts": "import { join } from 'node:path/win32';\nexport const a = join('p', 'q');"}, links: false),
  Project(name: "a free name of the entry is a package import", files: {"src/index.ts": "import { a } from './a';\nconsole.log(URL.name, a);", "src/a.ts": "import { join as URL } from 'node:path';\nexport const a = URL('p', 'q');"}, links: false),
  Project(name: "a direct eval may read any name", files: {"src/index.ts": "import { a } from './a';\nconst x = 5;\nconsole.log(x, a);", "src/a.ts": "const x = 1;\nexport const a = eval('x');"}, links: false),
]

guard args.len() == 1 else {
  print "usage: xsh dev/external/shared-names.xsh -- NODE"
  exit 2
}
let node = fp"{args[0]}"
let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
fp"{root}/package.json".write("{\"type\": \"module\"}")

## Relative specifiers name the emitted files, which Node needs in full.
proc modules_of(source: Path, out: Path, names: List[Str]) {
  let emitted = run.capture --text xsh src/xts.xsh -- transpile $source $out @names
  assert emitted.status.ok, emitted.stdout + emitted.stderr
  for name in names {
    let file = fp"{out}/{name.byte_slice(0, name.byte_len() - 3)}.js"
    var text = file.read_text()?
    for other in names {
      let base = other.byte_slice("src/".byte_len(), other.byte_len() - "src/".byte_len() - 3)
      text = text.replace(f"'./{base}'", with: f"'./{base}.js'")
    }
    file.write(text)
  }
}

var linked = 0
let failures = collect {
  for index in range(projects.len()) {
    let project = projects[index]
    let source = fp"{root}/{index}"
    let names = project.files.keys()
    for name in names {
      fp"{source}/{name}".parent().mkdir()
      fp"{source}/{name}".write(project.files[name])
    }
    let bundle = fp"{source}/bundle.js"
    let made = run.capture --text xsh src/xts.xsh -- bundle-library $source src/index.ts $bundle
    if !made.status.ok {
      yield f"{project.name}: refused" when project.links
      continue
    }
    if !project.links {
      yield f"{project.name}: linked, but must be refused"
      continue
    }
    modules_of(source, fp"{source}/modules", names)
    let one = run.capture --text $node fp"{source}/modules/src/index.js"
    let two = run.capture --text $node $bundle
    assert one.status.ok, f"{project.name}: {one.stderr}"
    if one.stdout != two.stdout or one.stdout == "" {
      yield f"{project.name}: the modules print {one.stdout.trim()}, the bundle prints {two.stdout.trim()}{two.stderr.trim()}"
      continue
    }
    let surface = "import(process.argv[1]).then((m) => console.log(JSON.stringify(Object.entries(m))))"
    let kept = run.capture --text $node -e $surface fp"{source}/modules/src/index.js"
    let made_surface = run.capture --text $node -e $surface $bundle
    yield f"{project.name}: the exports differ" unless kept.status.ok and kept.stdout == made_surface.stdout
    linked += 1
  }
}
for failure in failures { print $failure }
workspace.close()
assert failures.is_empty(), f"{failures.len()} of {projects.len()} projects differ"
print f"shared names: {linked} projects print and export the same from their modules and from the bundle, {projects.len() - linked} are refused"
