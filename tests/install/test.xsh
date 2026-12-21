use src.install.offline
use src.project.program

const root = p".work/tmp/install-test"
root.remove()
root.mkdir()
let registry = offline.fixture()
exit 1 unless offline.install(root, registry, "alpha", "1.0.0")? == .Installed
exit 2 unless fp"{root}/node_modules/alpha/index.js".read_text()? == "module.exports = require(\"beta\");\n"
exit 3 unless fp"{root}/node_modules/beta/index.js".read_text()? == "module.exports = 42;\n"
fp"{root}/node_modules".remove()
exit 4 unless offline.install(root, registry, "alpha", "1.0.0")? == .Installed
exit 5 unless fp"{root}/node_modules/beta/index.js".read_text()? == "module.exports = 42;\n"
fp"{root}/cache/beta-1.0.0".write("corrupt")
fp"{root}/node_modules".remove()
exit 6 unless offline.install(root, registry, "alpha", "1.0.0")? == .Integrity
exit 7 when fp"{root}/node_modules/alpha/index.js".exists()
exit 8 unless offline.install(root, registry, "alpha", "2.0.0")? == .Unsupported
exit 9 unless offline.install(root, registry, "../escape", "1.0.0")? == .Unsupported
var scripts = registry
scripts[0].scripts = true
exit 10 unless offline.install(root, scripts, "alpha", "1.0.0")? == .Unsupported
var dependency = registry
dependency[0].dependency = "beta@2.0.0"
exit 11 unless offline.install(root, dependency, "alpha", "1.0.0")? == .Unsupported
fp"{root}/cache".remove()
var corrupt = registry
corrupt[0].source = "corrupt"
exit 12 unless offline.install(root, corrupt, "alpha", "1.0.0")? == .Integrity
print "offline install: cold, warm, corruption, unsupported passed"

use src.install.archive as archives

const fixture_root = p".work/tmp/archive-install"
fixture_root.remove()
fixture_root.mkdir()
let a = fp"{fixture_root}/a/package"
a.mkdir()
fp"{a}/package.json".write("""{"name":"gadget","version":"2.3.0","dependencies":{"helper":"4.0.0"},"exports":{".":{"import":"./index.ts"}}}""")
fp"{a}/index.js".write("module.exports = require('helper');\n")
let b = fp"{fixture_root}/b/package"
b.mkdir()
fp"{b}/package.json".write("""{"name":"helper","version":"4.0.0","exports":{".":{"import":"./index.ts"}}}""")
fp"{b}/index.js".write("module.exports = 42;\n")
fp"{a}/index.ts".write("export { answer as result } from 'helper';")
fp"{b}/index.ts".write("export const answer = 42;")
let a_tar = fp"{fixture_root}/gadget.tar"
let b_tar = fp"{fixture_root}/helper.tar"
archive.create(a_tar, fp"{fixture_root}/a", [p"package"], .Tar)
archive.create(b_tar, fp"{fixture_root}/b", [p"package"], .Tar)
let registry_archives = [
  archives.Package(name: "gadget", version: "2.3.0", archive: a_tar, sha256: hash.sha256(a_tar)?.hex()),
  archives.Package(name: "helper", version: "4.0.0", archive: b_tar, sha256: hash.sha256(b_tar)?.hex()),
]
let target = fp"{fixture_root}/target"
target.mkdir()
exit 20 unless archives.install(target, registry_archives, "gadget", "2.3.0")? == .Installed
exit 21 unless fp"{target}/node_modules/helper/index.js".read_text()? == "module.exports = 42;\n"
exit 22 unless archives.install(target, registry_archives, "gadget", "2.3.0") is Err(_)
let generated = fp"{target}/node_modules/.xts-lock.json"
let restored = fp"{fixture_root}/restored"
restored.mkdir()
let reversed = [registry_archives[1], registry_archives[0]]
exit 55 unless archives.replay(restored, reversed, generated, "gadget", ">=2.0.0 <3.0.0")? == .Installed
exit 56 unless generated.read_text()? == fp"{restored}/node_modules/.xts-lock.json".read_text()?
fp"{restored}/main.ts".write("import { result as value } from 'gadget'; print(value);")
fp"{restored}/tsconfig.json".write(p"tests/graph/tsconfig.json".read_text()?)
let linked = program.directory(restored, .Bundle)?
exit 57 unless linked.diagnostics.is_empty() and linked.bundle == "const m2_0 = 42;\nprint(m2_0);\n"
let corrupt_target = fp"{fixture_root}/corrupt-target"
corrupt_target.mkdir()
var broken = registry_archives
broken[1].sha256 = "bad"
exit 23 unless archives.install(corrupt_target, broken, "gadget", "2.3.0")? == .Integrity
exit 24 when fp"{corrupt_target}/node_modules".exists()
exit 25 unless archives.install(corrupt_target, registry_archives, "../escape", "2.3.0")? == .Invalid
exit 26 unless archives.install(corrupt_target, registry_archives, "gadget", "9.0.0")? == .Invalid
exit 27 when fp"{corrupt_target}/node_modules".exists()
exit 28 unless archives.install(corrupt_target, [registry_archives[0]], "gadget", "2.3.0")? == .Invalid
exit 29 when fp"{corrupt_target}/node_modules".exists()
fp"{b}/package.json".write("""{"name":"helper","version":"4.0.0","scripts":{"install":"echo unsafe"}}""")
b_tar.remove()
archive.create(b_tar, fp"{fixture_root}/b", [p"package"], .Tar)
var scripted = registry_archives
scripted[1].sha256 = hash.sha256(b_tar)?.hex()
exit 30 unless archives.install(corrupt_target, scripted, "gadget", "2.3.0")? == .Unsupported
exit 31 when fp"{corrupt_target}/node_modules".exists()
fp"{b}/package.json".write("""{"name":"wrong","version":"4.0.0"}""")
b_tar.remove()
archive.create(b_tar, fp"{fixture_root}/b", [p"package"], .Tar)
scripted[1].sha256 = hash.sha256(b_tar)?.hex()
exit 32 unless archives.install(corrupt_target, scripted, "gadget", "2.3.0")? == .Invalid
exit 33 when fp"{corrupt_target}/node_modules".exists()
fp"{b}/package.json".write("""{"name":"helper","version":"4.0.0","exports":{".":{"import":"./index.ts"}}}""")
fp"{b}/link.js".symlink(to: p"index.js")
b_tar.remove()
archive.create(b_tar, fp"{fixture_root}/b", [p"package"], .Tar)
scripted[1].sha256 = hash.sha256(b_tar)?.hex()
exit 34 unless archives.install(corrupt_target, scripted, "gadget", "2.3.0") is Err(_)
exit 35 when fp"{corrupt_target}/node_modules".exists()
print "archive installation tests passed"

fp"{b}/link.js".remove()
b_tar.remove()
archive.create(b_tar, fp"{fixture_root}/b", [p"package"], .Tar)
let lockfile = fp"{fixture_root}/lock.json"
let a_digest = hash.sha256(a_tar)?.hex()
let b_digest = hash.sha256(b_tar)?.hex()
lockfile.write(f"""[{{"name":"gadget","version":"2.3.0","sha256":"{a_digest}"}},{{"name":"helper","version":"4.0.0","sha256":"{b_digest}"}}]""")
let replay_target = fp"{fixture_root}/replay"
replay_target.mkdir()
exit 36 unless archives.replay(replay_target, registry_archives, lockfile, "gadget", "2.3.0")? == .Installed
exit 37 unless fp"{replay_target}/node_modules/helper/index.js".read_text()? == "module.exports = 42;\n"
let range_replay_target = fp"{fixture_root}/range-replay"
range_replay_target.mkdir()
exit 52 unless archives.replay(range_replay_target, registry_archives, lockfile, "gadget", ">=2.0.0 <3.0.0")? == .Installed
let rejected_target = fp"{fixture_root}/rejected"
rejected_target.mkdir()
lockfile.write(f"""[{{"name":"gadget","version":"2.3.0","sha256":"{a_digest}"}},{{"name":"helper","version":"4.0.0","sha256":"bad"}}]""")
exit 38 unless archives.replay(rejected_target, registry_archives, lockfile, "gadget", "2.3.0")? == .Integrity
exit 39 when fp"{rejected_target}/node_modules".exists()
lockfile.write(f"""[{{"name":"gadget","version":"2.3.0","sha256":"{a_digest}"}}]""")
exit 40 unless archives.replay(rejected_target, registry_archives, lockfile, "gadget", "2.3.0")? == .Invalid
exit 41 when fp"{rejected_target}/node_modules".exists()
lockfile.write(f"""[{{"name":"gadget","version":"2.3.0","sha256":"{a_digest}"}},{{"name":"gadget","version":"2.3.0","sha256":"{a_digest}"}},{{"name":"helper","version":"4.0.0","sha256":"{b_digest}"}}]""")
exit 42 unless archives.replay(rejected_target, registry_archives, lockfile, "gadget", "2.3.0")? == .Invalid
exit 43 when fp"{rejected_target}/node_modules".exists()
lockfile.write(f"""[{{"name":"gadget","version":"2.3.0","sha256":"{a_digest}"}},{{"name":"helper","version":"4.0.0","sha256":"{b_digest}"}}]""")
fp"{a}/index.js".write("changed")
a_tar.remove()
archive.create(a_tar, fp"{fixture_root}/a", [p"package"], .Tar)
exit 44 unless archives.replay(rejected_target, registry_archives, lockfile, "gadget", "2.3.0")? == .Integrity
exit 45 when fp"{rejected_target}/node_modules".exists()
print "lockfile replay tests passed"
let c = fp"{fixture_root}/c/package"
c.mkdir()
fp"{c}/package.json".write("""{"name":"helper","version":"4.10.0"}""")
fp"{c}/index.js".write("new")
let c_tar = fp"{fixture_root}/new.tar"
archive.create(c_tar, fp"{fixture_root}/c", [p"package"], .Tar)
let choices = [registry_archives[1], archives.Package(name: "helper", version: "4.10.0", archive: c_tar, sha256: hash.sha256(c_tar)?.hex())]
let range_target = fp"{fixture_root}/range"
range_target.mkdir()
exit 46 unless archives.install(range_target, choices, "helper", ">=4.0.0 <5.0.0")? == .Installed
exit 47 unless fp"{range_target}/node_modules/helper/index.js".read_text()? == "new"
let bounded_target = fp"{fixture_root}/bounded"
bounded_target.mkdir()
exit 48 unless archives.install(bounded_target, choices, "helper", ">=4.0.0 <4.10.0")? == .Installed
exit 49 unless fp"{bounded_target}/node_modules/helper/index.js".read_text()? == "module.exports = 42;\n"
let pinned = fp"{fixture_root}/pinned"
pinned.mkdir()
let pins = fp"{bounded_target}/node_modules/.xts-lock.json"
exit 58 unless archives.replay(pinned, choices, pins, "helper", ">=4.0.0 <5.0.0")? == .Installed
exit 59 unless fp"{pinned}/node_modules/helper/index.js".read_text()? == "module.exports = 42;\n"
let unsupported_target = fp"{fixture_root}/unsupported"
unsupported_target.mkdir()
for invalid in [
  "", "^", "~", "^4.0.0-beta", "~4.0.0+build", "^04.0.0", "4.x.2", "4..x",
  "4.", "4.x.x.x", "4.xtra", "latest", ">=4 <", ">=4 <4", "4 -", ">4 <5 >=6", "1000000000.x",
  "4 || ", "|| 4", "4 || || 5", "4 | 5", "4|||5", "4 || latest", "4 || 5.x.2", "4 || >=5 <5",
  "4.0.0-beta || 4", "4 || 18446744073709551616.0.0", "18446744073709551616.0.0 || 4",
] {
  exit 50 unless archives.install(unsupported_target, choices, "helper", invalid)? == .Unsupported
}
exit 51 when fp"{unsupported_target}/node_modules".exists()
print "bounded version selection tests passed"
let duplicates = [choices[1], choices[0], choices[0]]
exit 53 unless archives.install(unsupported_target, duplicates, "helper", ">=4.0.0 <5.0.0")? == .Invalid
exit 54 when fp"{unsupported_target}/node_modules".exists()

var versions = choices
for version in ["5.0.0", "4.0.9", "0.3.0", "0.2.8", "0.2.1", "0.0.2", "0.0.1", "0.0.0"] {
  fp"{c}/package.json".write(f"""{{"name":"helper","version":"{version}"}}""")
  fp"{c}/index.js".write(version)
  let tar = fp"{fixture_root}/{version}.tar"
  archive.create(tar, fp"{fixture_root}/c", [p"package"], .Tar)
  versions += [archives.Package(name: "helper", version:, archive: tar, sha256: hash.sha256(tar)?.hex())]
}
let selected = fp"{fixture_root}/selected"
selected.mkdir()
for pair in [
  ["^4.0.0", "new"],
  ["~4.0.0", "4.0.9"],
  ["^0.2.1", "0.2.8"],
  ["^0.0.1", "0.0.1"],
  ["^0.0.0", "0.0.0"],
  ["~0.0.0", "0.0.2"],
  ["*", "5.0.0"],
  ["x", "5.0.0"],
  ["X", "5.0.0"],
  ["4", "new"],
  ["4.0", "4.0.9"],
  ["4.x.x", "new"],
  ["4.X", "new"],
  ["4.0.*", "4.0.9"],
  ["=4.x", "new"],
  ["^4", "new"],
  ["~4.0", "4.0.9"],
  ["^0", "0.3.0"],
  ["^0.0", "0.0.2"],
  ["^0.2.x", "0.2.8"],
  ["~0.0.x", "0.0.2"],
  [">4.0 <5", "new"],
  ["<=4.0", "4.0.9"],
  [">=4.0.9 <=4.1", "4.0.9"],
  ["0.0 - 0.2", "0.2.8"],
  ["4 - 4.0.9", "4.0.9"],
  ["<4.0.9", "module.exports = 42;\n"],
  [">=5", "5.0.0"],
  ["^4.0.0 || ^5.0.0", "5.0.0"],
  ["5||4", "5.0.0"],
  ["4.0.x || 0.2.x", "4.0.9"],
  ["^0.2 || >=4 <4.10 || 6", "4.0.9"],
  ["4 || 4.0.*", "new"],
  ["4.0.0 - 4.0.9 || ^0.0.1", "4.0.9"],
  ["4.0.0||4.10.0", "new"],
  ["  4  ||  0  ", "new"],
] {
  exit 65 unless archives.install(selected, versions, "helper", pair[0])? == .Installed
  exit 66 unless fp"{selected}/node_modules/helper/index.js".read_text()? == pair[1]
  fp"{selected}/node_modules".remove()
}
exit 67 unless archives.install(selected, versions, "helper", "^0.2.9")? == .Invalid
assert archives.install(selected, versions, "helper", ">5.x")? == .Invalid
assert archives.install(selected, versions, "helper", "4.1.x")? == .Invalid
assert archives.install(selected, versions, "helper", "4.1.x || 8")? == .Invalid
assert archives.replay(selected, versions, pins, "helper", "4 || latest")? == .Unsupported
assert archives.replay(selected, versions, pins, "helper", "0.x || 4.10.x")? == .Invalid
assert archives.replay(selected, versions, pins, "helper", "5.x || 4.0.0")? == .Installed
assert fp"{selected}/node_modules/.xts-lock.json".read_bytes()? == pins.read_bytes()?
fp"{selected}/node_modules".remove()
assert archives.replay(selected, versions, pins, "helper", "4.10.x")? == .Invalid
assert archives.replay(selected, versions, pins, "helper", "4.x")? == .Installed
assert fp"{selected}/node_modules/.xts-lock.json".read_bytes()? == pins.read_bytes()?
fp"{selected}/node_modules".remove()
var wildcard_candidate = versions
wildcard_candidate[0].version = "4.x"
assert archives.install(selected, wildcard_candidate, "helper", "*")? == .Unsupported
exit 68 unless archives.replay(selected, versions, pins, "helper", "~4.0.1")? == .Invalid
var damaged = versions
damaged[0].sha256 = "bad"
exit 72 unless archives.replay(selected, damaged, pins, "helper", "^4.0.0")? == .Integrity
exit 69 when fp"{selected}/node_modules".exists()
exit 70 unless archives.replay(selected, versions, pins, "helper", "^4.0.0")? == .Installed
exit 71 unless fp"{selected}/node_modules/.xts-lock.json".read_text()? == pins.read_text()?
print "stable range selection and exact replay tests passed"

let installed = fp"{selected}/node_modules"
let active_lock = fp"{installed}/.xts-lock.json"
let initial = fs.stat(installed)?
let edited = fp"{installed}/helper/index.js"
let original = edited.read_text()?
let unknown = fp"{installed}/helper/.private"
unknown.write("preserve")
exit 73 unless archives.update(selected, choices, "helper", "^4.0.0")? == .Integrity
exit 74 unless unknown.read_text()? == "preserve"
unknown.remove()
edited.write("changed")
exit 75 unless archives.update(selected, choices, "helper", "^4.0.0")? == .Integrity
exit 76 unless edited.read_text()? == "changed"
edited.remove()
edited.symlink(to: p"package.json")
exit 77 unless archives.update(selected, choices, "helper", "^4.0.0")? == .Integrity
exit 78 unless edited.readlink()? == p"package.json"
edited.remove()
edited.write(original)
var failed = choices
failed[1].sha256 = "bad"
exit 79 unless archives.update(selected, failed, "helper", "^4.0.0")? == .Integrity
exit 80 unless archives.update(selected, choices, "helper", "5.0.0")? == .Invalid
exit 81 unless fs.stat(installed)?.ino == initial.ino and active_lock.read_bytes()? == pins.read_bytes()?
exit 82 unless edited.read_text()? == original
let busy = fs.lock(selected)?
exit 92 unless archives.update(selected, choices, "helper", "^4.0.0") is Err(is WouldBlock)
fs.unlock(busy)
exit 93 unless fs.stat(installed)?.ino == initial.ino and edited.read_text()? == original
let abandoned = fp"{selected}/abandoned"
abandoned.mkdir()
exit 83 unless archives.install(abandoned, choices, "helper", "^4.0.0")? == .Installed
let prepared = fp"{abandoned}/node_modules"
exit 84 unless archives.update(selected, choices, "helper", "^4.0.0")? == .Installed
exit 85 unless edited.read_text()? == "new" and active_lock.read_bytes()? == fp"{prepared}/.xts-lock.json".read_bytes()?
let committed = fs.stat(installed)?
exit 86 unless archives.update(selected, choices, "helper", "^4.0.0")? == .Installed
exit 87 unless fs.stat(installed)?.ino == committed.ino
exit 88 unless (fs.children(selected)? |> count()) == 2
exit 94 unless archives.update(abandoned, choices, "helper", "4.0.0")? == .Installed
fs.rename_exchange(prepared, installed)
let interrupted = fs.stat(installed)?
exit 95 unless archives.update(selected, choices, "helper", "4.0.0")? == .Installed
exit 96 unless fs.stat(installed)?.ino == interrupted.ino and active_lock.read_bytes()? == pins.read_bytes()?
exit 97 unless fp"{prepared}/helper/index.js".read_text()? == "new"
fs.rename_exchange(prepared, installed)
let after_exchange = fs.stat(installed)?
let new_lock = active_lock.read_bytes()?
let conflicting = fp"{installed}/helper/local-edit"
conflicting.write("keep")
exit 100 unless archives.update(selected, choices, "helper", "4.0.0")? == .Integrity
exit 101 unless fs.stat(installed)?.ino == after_exchange.ino and active_lock.read_bytes()? == new_lock
exit 102 unless conflicting.read_text()? == "keep" and edited.read_text()? == "new"
conflicting.remove()
var unavailable_current = choices
unavailable_current[1].sha256 = "bad"
exit 103 unless archives.update(selected, unavailable_current, "helper", "4.0.0")? == .Integrity
exit 104 unless fs.stat(installed)?.ino == after_exchange.ino and active_lock.read_bytes()? == new_lock
exit 105 unless edited.read_text()? == "new"
exit 106 unless archives.update(selected, choices, "helper", "4.0.0")? == .Installed
exit 107 unless active_lock.read_bytes()? == pins.read_bytes()? and edited.read_text()? == original
let retried = fs.stat(installed)?
exit 108 unless archives.update(selected, choices, "helper", "4.0.0")? == .Installed
exit 109 unless fs.stat(installed)?.ino == retried.ino and active_lock.read_bytes()? == pins.read_bytes()?
let foreign = fp"{fixture_root}/foreign"
foreign.mkdir()
let unowned = fp"{foreign}/node_modules"
unowned.symlink(to: p"../selected/node_modules")
exit 89 unless archives.update(foreign, choices, "helper", "^4.0.0")? == .Invalid
exit 90 unless unowned.readlink()? == p"../selected/node_modules" and edited.read_text()? == original
unowned.remove()
unowned.mkdir()
exit 91 unless archives.update(foreign, choices, "helper", "4.0.0")? == .Invalid
let foreign_lock = fp"{unowned}/.xts-lock.json"
foreign_lock.symlink(to: p"../../selected/node_modules/.xts-lock.json")
exit 98 unless archives.update(foreign, choices, "helper", "^4.0.0")? == .Invalid
exit 99 unless foreign_lock.is_symlink()
print "offline updates, rejected edits and retry tests passed"

let scoped = fp"{fixture_root}/scoped"
scoped.mkdir()
for invalid in ["@/tool", "@scope/", "@scope", "@scope/../tool", "@scope/@tool", "scope/tool", "@scope/tool/more", "@scope/.."] {
  let forbidden = archives.Package(name: invalid, version: "1.0.0", archive: a_tar, sha256: "bad")
  exit 60 unless archives.install(scoped, [forbidden], invalid, "1.0.0")? == .Invalid
}
exit 61 when fp"{scoped}/node_modules".exists()
fp"{a}/package.json".write("""{"name":"@demo/tools","version":"1.0.0","exports":{"./answer":"./index.ts"},"dependencies":{"@demo/helper":"4.0.x || 5.x"}}""")
fp"{a}/index.ts".write("export { answer as result } from '@demo/helper';")
fp"{b}/package.json".write("""{"name":"@demo/helper","version":"4.0.0","exports":{".":"./index.ts"}}""")
let tool_tar = fp"{fixture_root}/tools.tar"
let helper_tar = fp"{fixture_root}/scoped-helper.tar"
archive.create(tool_tar, fp"{fixture_root}/a", [p"package"], .Tar)
archive.create(helper_tar, fp"{fixture_root}/b", [p"package"], .Tar)
let scoped_packages = [
  archives.Package(name: "@demo/tools", version: "1.0.0", archive: tool_tar, sha256: hash.sha256(tool_tar)?.hex()),
  archives.Package(name: "@demo/helper", version: "4.0.0", archive: helper_tar, sha256: hash.sha256(helper_tar)?.hex()),
]
exit 62 unless archives.install(scoped, scoped_packages, "@demo/tools", "1.0.0")? == .Installed
let copy = fp"{fixture_root}/scoped-copy"
copy.mkdir()
let scoped_lock = fp"{scoped}/node_modules/.xts-lock.json"
exit 63 unless archives.replay(copy, scoped_packages, scoped_lock, "@demo/tools", "1.0.0")? == .Installed
fp"{copy}/main.ts".write("import { result as value } from '@demo/tools/answer'; print(value);")
fp"{copy}/tsconfig.json".write(p"tests/graph/tsconfig.json".read_text()?)
exit 64 unless program.directory(copy, .Bundle)? == linked

fp"{b}/package.json".write("""{"name":"@demo/helper","version":"4.0.1","exports":{".":"./index.ts"}}""")
fp"{b}/index.ts".write("export const answer = 84;")
let patch_tar = fp"{fixture_root}/scoped-patch.tar"
archive.create(patch_tar, fp"{fixture_root}/b", [p"package"], .Tar)
let patch = archives.Package(name: "@demo/helper", version: "4.0.1", archive: patch_tar, sha256: hash.sha256(patch_tar)?.hex())
let available = scoped_packages + [patch]
let modules = fp"{copy}/node_modules"
let current_lock = fp"{modules}/.xts-lock.json"
let saved = scoped_lock.read_bytes()?
assert archives.update(copy, available, "@demo/tools", "1.0.0")? == .Installed
let upgraded = current_lock.read_bytes()?
let upgraded_output = program.directory(copy, .Bundle)?
assert upgraded != saved and upgraded_output.diagnostics.is_empty() and upgraded_output.bundle == "const m2_0 = 84;\nprint(m2_0);\n"
let upgraded_id = fs.stat(modules)?.ino
let incomplete = fp"{fixture_root}/incomplete-lock.json"
assert archives.update(copy, available, "@demo/tools", "1.0.0", frozen_lockfile: incomplete) is Err(is NotFound)
incomplete.write(json.encode([{name: "@demo/tools", version: "1.0.0", sha256: scoped_packages[0].sha256}])?)
assert archives.update(copy, available, "@demo/tools", "1.0.0", frozen_lockfile: incomplete)? == .Invalid
assert archives.update(copy, available, "@demo/tools", "2.0.0", frozen_lockfile: scoped_lock)? == .Invalid
assert archives.update(copy, [patch, scoped_packages[0]], "@demo/tools", "1.0.0", frozen_lockfile: scoped_lock)? == .Invalid
let linked_lock = fp"{fixture_root}/linked-lock"
linked_lock.symlink(to: p"scoped/node_modules/.xts-lock.json")
assert archives.update(copy, available, "@demo/tools", "1.0.0", frozen_lockfile: linked_lock)? == .Invalid
var damaged_rollback = available
damaged_rollback[1].archive = patch_tar
assert archives.update(copy, damaged_rollback, "@demo/tools", "1.0.0", frozen_lockfile: scoped_lock)? == .Integrity
assert fs.stat(modules)?.ino == upgraded_id and current_lock.read_bytes()? == upgraded
assert program.directory(copy, .Bundle)? == upgraded_output
assert archives.update(copy, available, "@demo/tools", "^1.0.0", frozen_lockfile: scoped_lock)? == .Installed
assert current_lock.read_bytes()? == saved and scoped_lock.read_bytes()? == saved
assert program.directory(copy, .Bundle)? == linked
let rolled_back = fs.stat(modules)?.ino
assert archives.update(copy, available, "@demo/tools", "1.0.0", frozen_lockfile: scoped_lock)? == .Installed
assert fs.stat(modules)?.ino == rolled_back and current_lock.read_bytes()? == saved
print "frozen transitive rollback and retry tests passed"

fp"{b}/package.json".write("""{"name":"@demo/helper","version":"5.0.0","exports":{".":"./index.ts"}}""")
fp"{b}/index.ts".write("export const answer = 105;")
let major_tar = fp"{fixture_root}/scoped-major.tar"
archive.create(major_tar, fp"{fixture_root}/b", [p"package"], .Tar)
let major = archives.Package(name: "@demo/helper", version: "5.0.0", archive: major_tar, sha256: hash.sha256(major_tar)?.hex())
let both = [major, @available]
assert archives.update(copy, both, "@demo/tools", "1 || 2")? == .Installed
let major_output = program.directory(copy, .Bundle)?
assert major_output.diagnostics.is_empty() and major_output.bundle == "const m2_0 = 105;\nprint(m2_0);\n"
let major_lock = current_lock.read_bytes()?
let major_id = fs.stat(modules)?.ino
assert archives.update(copy, both, "@demo/tools", "1 || latest", frozen_lockfile: scoped_lock)? == .Unsupported
assert fs.stat(modules)?.ino == major_id and current_lock.read_bytes()? == major_lock
assert program.directory(copy, .Bundle)? == major_output
assert archives.update(copy, both, "@demo/tools", "2 || 1", frozen_lockfile: scoped_lock)? == .Installed
assert current_lock.read_bytes()? == saved and program.directory(copy, .Bundle)? == linked
print "stable disjunction selection and frozen rollback tests passed"

let canonical = json.encode([
  {name: "@demo/helper", version: "4.0.0", sha256: scoped_packages[1].sha256},
  {name: "@demo/tools", version: "1.0.0", sha256: scoped_packages[0].sha256},
])?
assert current_lock.read_text()? == canonical
let reverse_lock = fp"{fixture_root}/reverse-lock.json"
reverse_lock.write(json.encode([
  {name: "@demo/tools", version: "1.0.0", sha256: scoped_packages[0].sha256},
  {name: "@demo/helper", version: "4.0.0", sha256: scoped_packages[1].sha256},
])?)
let stable_id = fs.stat(modules)?.ino
assert archives.update(copy, both, "@demo/tools", "1.0.0", frozen_lockfile: reverse_lock)? == .Installed
assert fs.stat(modules)?.ino == stable_id and current_lock.read_text()? == canonical
assert program.directory(copy, .Bundle)? == linked

let extra = fp"{fixture_root}/extra/package"
extra.mkdir()
fp"{extra}/package.json".write("""{"name":"unused","version":"1.0.0"}""")
fp"{extra}/index.js".write("unused")
let extra_tar = fp"{fixture_root}/unused.tar"
archive.create(extra_tar, fp"{fixture_root}/extra", [p"package"], .Tar)
let extra_pin = archives.Package(name: "unused", version: "1.0.0", archive: extra_tar, sha256: hash.sha256(extra_tar)?.hex())
let excess_lock = fp"{fixture_root}/excess-lock.json"
excess_lock.write(json.encode([
  {name: "@demo/helper", version: "4.0.0", sha256: scoped_packages[1].sha256},
  {name: "@demo/tools", version: "1.0.0", sha256: scoped_packages[0].sha256},
  {name: "unused", version: "1.0.0", sha256: extra_pin.sha256},
])?)
assert archives.update(copy, [@both, extra_pin], "@demo/tools", "1.0.0", frozen_lockfile: excess_lock)? == .Invalid
assert fs.stat(modules)?.ino == stable_id and current_lock.read_text()? == canonical
assert !fp"{modules}/unused".exists()?
assert program.directory(copy, .Bundle)? == linked

let stray = fp"{modules}/@demo/helper/local.txt"
stray.write("preserve")
assert archives.update(copy, both, "@demo/tools", "1.0.0", frozen_lockfile: scoped_lock)? == .Integrity
assert fs.stat(modules)?.ino == stable_id and current_lock.read_text()? == canonical
assert stray.read_text()? == "preserve" and program.directory(copy, .Bundle)? == linked
stray.remove()
assert archives.update(copy, both, "@demo/tools", "1.0.0", frozen_lockfile: reverse_lock)? == .Installed
assert fs.stat(modules)?.ino == stable_id and current_lock.read_text()? == canonical
print "canonical locks, unreachable pins and transitive edit preservation passed"
