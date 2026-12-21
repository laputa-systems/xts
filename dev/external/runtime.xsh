use src.core.model
use src.emit.printer
use src.parser.parser

type Fixture = {name: Str, directory: Str, files: List[Str], probe: Str, expected: Str}
type MapEntry = {name: Str, source: Str, code: Str, mappings: Str}

guard args.len() == 1 else {
  print "usage: xsh dev/external/runtime.xsh -- BUN"
  exit 2
}
let bun = fp"{args[0]}"
let digest = hash.sha256(bun)?.hex()
guard digest in [
  "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00",
  "f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916",
] else {
  print f"Unexpected Bun digest {digest}"
  exit 1
}
let fixtures = [
  Fixture(
    name: "tinyspy",
    directory: "tests/external/tinyspy/src",
    files: ["constants", "index", "internal", "restoreAll", "spy", "spyOn", "utils"],
    probe: "dev/external/runtime/tinyspy.js",
    expected: "dev/external/runtime/tinyspy.expected",
  ),
  Fixture(name: "mitt", directory: "tests/external/mitt/src", files: ["index"], probe: "dev/external/runtime/mitt.js", expected: "dev/external/runtime/mitt.expected"),
]
let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let maps: List[MapEntry] = collect {
  for fixture in fixtures {
    let original = fs.tempdir_in(p".work/tmp")?
    let emitted = fs.tempdir_in(p".work/tmp")?
    let original_root = original.host_path()?
    let emitted_root = emitted.host_path()?
    let probe = fp"{fixture.probe}".read_text()?
    var id = 0
    for name in fixture.files {
      let text = fp"{fixture.directory}/{name}.ts".read_text()?
      let parsed = parser.parse(model.Source(id: model.FileId(id), name: f"{name}.ts", text:))
      exit 1 unless parsed.diagnostics.is_empty()
      let output = printer.emit(parsed, false)?
      original.write(fp"{name}.ts".require()?, text)
      emitted.write(fp"{name}.js".require()?, output.code)
      yield MapEntry(name: f"{fixture.name}/{name}", source: text, ...output)
      id += 1
    }
    original.write(p"probe.js", probe.replace(".EXT", with: ".ts"))
    emitted.write(p"probe.js", probe.replace(".EXT", with: ".js"))
    let expected = fp"{fixture.expected}".read_text()?
    let source_run = run.capture --text --timeout=20s $bun --no-install fp"{original_root}/probe.js"
    guard source_run.status.ok and source_run.stdout == expected and source_run.stderr == "" else {
      print f"{fixture.name}: TypeScript source run differs from {fixture.expected}"
      print $source_run.stdout
      print $source_run.stderr
      exit 1
    }
    let emitted_run = run.capture --text --timeout=20s $bun --no-install fp"{emitted_root}/probe.js"
    guard emitted_run.status.ok and emitted_run.stdout == expected and emitted_run.stderr == "" else {
      print f"{fixture.name}: emitted JavaScript run differs from the TypeScript run"
      print $emitted_run.stdout
      print $emitted_run.stderr
      exit 1
    }
    if fixture.name == "mitt" {
      let broken = emitted.read_text(p"index.js")?.replace("handlers.push(handler)", with: "handlers.unshift(handler)")
      exit 1 if broken == emitted.read_text(p"index.js")?
      emitted.write(p"index.js", broken)
      let control = run.capture --text --timeout=20s $bun --no-install fp"{emitted_root}/probe.js"
      guard control.status.ok and control.stdout != expected else {
        print "negative control: a corrupted emit matched the expected output"
        exit 1
      }
      print "mitt: corrupted emit control rejected"
    }
    original.close()
    emitted.close()
    print f"{fixture.name}: {fixture.files.len()} files, source and emitted runtime outputs match"
  }
}
workspace.write(p"maps.json", json.encode(maps)?)
let checked = run.capture --text --timeout=20s $bun --no-install dev/external/runtime/maps.js fp"{root}/maps.json"
guard checked.status.ok and checked.stderr == "" else {
  print "source map check failed"
  print $checked.stdout
  print $checked.stderr
  exit 1
}
print $checked.stdout
workspace.close()
