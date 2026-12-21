use src.core.model
use src.emit.printer
use src.parser.parser

exit 2 unless args.len() == 1
let bun = fp"{args[0]}"
exit 1 unless hash.sha256(bun)?.hex() in ["1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00", "f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916"]
const source = p"tests/external/tinyspy/src/utils.ts"
exit 1 unless hash.sha256(source)?.hex() == "5bb79ea92c648ff8800257368a0ad51028517c5123635412acd119159e4b07f9"
let text = source.read_text()?
let parsed = parser.parse(model.Source(id: model.FileId(0), name: "utils.ts", text:))
let emitted = printer.emit(parsed, false)?
const probe = """
import { assert, isType, isPromise, define, defineValue } from './utils.EXT';
assert(true, 'ok');
try { assert(false, 'failed'); } catch (e) { console.log(e.name, e.message); }
console.log(isType('function', assert), isType('string', 1), isType('object', null));
console.log(isPromise(Promise.resolve()), isPromise({then() {}}));
const obj = {};
const key = Symbol();
define(obj, 'n', {get() { return 12 }, enumerable: true});
defineValue(obj, key, 34);
console.log(obj.n, obj[key], Object.keys(obj).join(), Object.getOwnPropertyDescriptor(obj, key).writable);
"""
const expected = "Error failed\ntrue false true\ntrue false\n12 34 n false\n"
for extension in ["ts", "js"] {
  let workspace = fs.tempdir_in(p".work/tmp")?
  let root = workspace.host_path()?
  workspace.write(fp"utils.{extension}".require()?, if extension == "ts" { text } else { emitted.code })
  workspace.write(p"probe.js", probe.replace(".EXT", with: "." + extension))
  let result = run.capture --text --timeout=10s $bun --no-install fp"{root}/probe.js"
  exit 1 unless result.status.ok and result.stdout == expected and result.stderr == ""
  workspace.close()
  print f"utils.{extension}: all five exports matched"
}
