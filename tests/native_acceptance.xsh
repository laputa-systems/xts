use dev.perf.native_acceptance_receipts as native

const sha = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const other = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const rev = "0123456789abcdef0123456789abcdef01234567"
const yes = {count: 1, ns: 42}
const no = {count: 0, ns: 0}
let id = native.Identity(runtime_revision: rev, target: "x86_64-unknown-linux-musl", profile: "verification",
  toolchain_envelope: sha, translator_sha256: sha)
let plan = native.Plan(expected: id, archive_sha256: sha, manifest_sha256: sha, pin_file: "/pin.json",
  pin_sha256: sha, archive_cache: "/archive", installed_cache: "/installed", offline: true,
  buildlib_checkout: "/buildlib", buildlib_revision: rev, xsh_checkout: "/xsh", xts_revision: rev)
native.check_plan(plan)
assert native.check_plan({...plan, pin_file: ""}) is Err(_)
assert native.check_plan({...plan, expected: {...id, target: "aarch64-unknown-linux-musl"}}) is Err(_)
assert native.check_plan({...plan, expected: {...id, runtime_revision: "main"}}) is Err(_)
assert native.check_plan({...plan, manifest_sha256: ""}) is Err(_)

let row = native.Build(route: "prebuilt-kit", runtime_revision: rev, target: id.target, profile: id.profile,
  manifest_sha256: sha, toolchain_envelope: sha, translator_sha256: sha, rustc_units: 1, output: "/out",
  program_sha256: sha, output_sha256: sha, package_format: "embedded-proof",
  package_members: [{name: name, size: 1, sha256: sha, mode: 0o644} for name in ["compiled.rs", "sources", "image", "proof"]])
let line = "native-kit-receipt\t" + json.encode(row)? + "\n"
assert native.check_build(line, plan, sha, "/out", sha)? == row
assert native.check_build("", plan, sha, "/out", sha) is Err(_)
assert native.check_build(line + line, plan, sha, "/out", sha) is Err(_)
assert native.check_build(line, plan, sha, "/out", other) is Err(_)
assert native.check_build(line, plan, other, "/out", sha) is Err(_)
assert native.check_build(line, plan, sha, "/elsewhere", sha) is Err(_)
for bad in [
  {...row, runtime_revision: "main"}, {...row, route: "cargo"},
  {...row, rustc_units: 2}, {...row, package_format: "full-verification"},
  {...row, package_members: row.package_members[..3]},
  {...row, package_members: row.package_members + [row.package_members[0]]},
] {
  assert native.check_build("native-kit-receipt\t" + json.encode(bad)?, plan, sha, "/out", sha) is Err(_)
}
let actual = native.split_dispatch(b"first\nxsh-native-dispatch\t1\t/xts/src/emit/printer.xsh.emit\nlast\n", "/xts/src")?
assert actual.stderr == b"first\nlast\n"
assert actual.dispatch == ["/xts/src/emit/printer.xsh.emit"]
assert native.split_dispatch(b"not dispatch\n", "/xts/src") is Err(_)
assert native.split_dispatch(b"xsh-native-dispatch\t-1\t/xts/src/emit.xsh.emit\n", "/xts/src") is Err(_)
assert native.split_dispatch(b"xsh-native-dispatch\t1\t/other/src/emit.xsh.emit\n", "/xts/src") is Err(_)
assert native.split_dispatch(b"xsh-native-dispatch\t1\t/xts/src/emit.xsh.emit\tbad\n", "/xts/src") is Err(_)

let trusted = {decode: yes, structure: yes, proof: yes, full: no}
native.check_phases("trusted", trusted)
native.check_phases("full", {...trusted, proof: no, full: yes})
native.check_phases("oracle", {...trusted, full: yes})
assert native.check_phases("oracle", trusted) is Err(_)
assert native.check_phases("full", trusted) is Err(_)
assert native.check_phases("trusted", {...trusted, full: yes}) is Err(_)
assert native.check_phases("trusted", {...trusted, decode: no}) is Err(_)
assert native.check_phases("trusted", {...trusted, proof: {count: 1, ns: -1}}) is Err(_)
print "native consumer acceptance controls passed"
