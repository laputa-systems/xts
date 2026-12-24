use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports

type Corruption = {file: Str, from: Str, to: Str}
type Fixture = {name: Str, directory: Str, files: List[Str], digests: List[Str], probe: Str, expected: Str, control: Corruption? = null, portable: Bool = false, assets: List[Str] = [], reference: Str = ""}
type MapEntry = {name: Str, source: Str, code: Str, mappings: Str}

guard args.len() in [1, 2] else {
  print "usage: xsh dev/external/runtime.xsh -- BUN [NODE]"
  exit 2
}
let bun = fp"{args[0]}"
let node = fp"{args[-1]}"
let with_node = args.len() == 2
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
    digests: [
      "d24320e4ac82f34c133112e31da7545a87e0d87d6a60feb33dd7702bdc8464d6",
      "e9d763bea244d0470195fe0990fdd3a4af92906c5dd0123794affb6c77e8004c",
      "c92dfcd694609392be820b0a0ad065bcf51c60450adc02434551ce690085801e",
      "66545000ae7907657f282e75c00e9bc197189c138a91ed97a9fbd1a6a8f72715",
      "5270ba24c1ed7426743d6e309926c26014cf73e30bf2b954b4b62be77dae9eb7",
      "69854800be0de8d4c3049ba473644414f430b85bf3c0f238aaa792827bb42e9f",
      "5bb79ea92c648ff8800257368a0ad51028517c5123635412acd119159e4b07f9",
    ],
    probe: "dev/external/runtime/tinyspy.js",
    expected: "dev/external/runtime/tinyspy.expected",
  ),
  Fixture(
    name: "mitt",
    directory: "tests/external/mitt/src",
    files: ["index"],
    digests: ["1536a2dd71d64785d811076beee6d970583ca555dd34ce839face641a200054b"],
    probe: "dev/external/runtime/mitt.js",
    expected: "dev/external/runtime/mitt.expected",
    control: Corruption(file: "index", from: "handlers.push(handler)", to: "handlers.unshift(handler)"),
  ),
  Fixture(
    name: "operators",
    directory: "dev/external/runtime/operators",
    files: ["table", "flow"],
    digests: ["a1882b829d22ecc7e091fbf92149eb27ff40d79580545c2f461989b248238590", "127da14370db7036b847a036a4c9a04b53c21e73dd33aff9bda39e53a664e967"],
    probe: "dev/external/runtime/operators.js",
    expected: "dev/external/runtime/operators.expected",
    control: Corruption(file: "flow", from: "i <= n", to: "i < n"),
  ),
  Fixture(
    name: "elision",
    directory: "dev/external/runtime/elision",
    files: ["types", "main"],
    digests: ["f359b5537aaf1abf75eae67cbcf8574dfcdd468bb0107b9097c70a11f93e25ee", "85a5baf1b8a94f9a867ddd313127936cdad3c1f3417f8383c1359e9d4ad699d4"],
    probe: "dev/external/runtime/elision.js",
    expected: "dev/external/runtime/elision.expected",
  ),
  Fixture(
    name: "typeonly",
    directory: "dev/external/runtime/typeonly",
    files: ["types", "shapes", "main"],
    digests: ["07cba2c544974fea185118adf12cafdb36b11190c60f28752abbadc74a67edc2", "b378276b7a877da1aabb991ad8f9a4b72bcff1b97dd07556f87f00531d0a6595", "946fed1b711afb1a6ebc2d7cb054b58d969077eaf3673e925505303888562002"],
    probe: "dev/external/runtime/typeonly.js",
    expected: "dev/external/runtime/typeonly.expected",
    control: Corruption(file: "main", from: "this.meters * by", to: "this.meters + by"),
  ),
  Fixture(
    name: "switching",
    directory: "dev/external/runtime/switching",
    files: ["classify", "chain"],
    digests: ["2bc8f8ade3142bd35e7c6c8339ccaf5b9fee402590433e33a22426e42d0aaf35", "8ed43774aa13fd0e76fbc352ed56a2bd98d3ce7f6ffc67218c332141ef775710"],
    probe: "dev/external/runtime/switching.js",
    expected: "dev/external/runtime/switching.expected",
    control: Corruption(file: "classify", from: "out.push(\"two\"); break;", to: "out.push(\"two\");"),
    portable: true,
  ),
  Fixture(
    name: "labels",
    directory: "dev/external/runtime/labels",
    files: ["search"],
    digests: ["2087c3bee3d9441aa9ac687b5d389cae1c17b33f151ed66f5e16bceaf2f3d52a"],
    probe: "dev/external/runtime/labels.js",
    expected: "dev/external/runtime/labels.expected",
    control: Corruption(file: "search", from: "break rows;", to: "break;"),
    portable: true,
  ),
  Fixture(
    name: "classes",
    directory: "dev/external/runtime/classes",
    files: ["shapes"],
    digests: ["c408b969097cf4320c01e2f1102b951eac3143e241bffe3580df04f26dc9740a"],
    probe: "dev/external/runtime/classes.js",
    expected: "dev/external/runtime/classes.expected",
    control: Corruption(file: "shapes", from: "this.count += this.step;", to: "this.count = this.step;"),
    portable: true,
  ),
  Fixture(
    name: "spreading",
    directory: "dev/external/runtime/spreading",
    files: ["combine"],
    digests: ["f73288c55782d71b69b7a601cfdd3d043998e27f5c62d41ac1278f7965cfa6a3"],
    probe: "dev/external/runtime/spreading.js",
    expected: "dev/external/runtime/spreading.expected",
    control: Corruption(file: "combine", from: "super(first, ...rest, first)", to: "super(first, ...rest)"),
    portable: true,
  ),
  Fixture(
    name: "numbers",
    directory: "dev/external/runtime/numbers",
    files: ["numbers"],
    digests: ["a219b702e6c0abebc30c37f8a192e73f13e544b87df5d1ebf939b172d903f905"],
    probe: "dev/external/runtime/numbers.js",
    expected: "dev/external/runtime/numbers.expected",
    control: Corruption(file: "numbers", from: "0o17", to: "0o16"),
    portable: true,
  ),
  Fixture(
    name: "toplevel",
    directory: "dev/external/runtime/toplevel",
    files: ["main"],
    digests: ["565b1fd0d0971348e27f4826867970da4551d3a3baffd9b91250be2d13503deb"],
    probe: "dev/external/runtime/toplevel.js",
    expected: "dev/external/runtime/toplevel.expected",
    control: Corruption(file: "main", from: "counter += by;", to: "counter = by;"),
    portable: true,
  ),
  Fixture(
    name: "asynchronous",
    directory: "dev/external/runtime/asynchronous",
    files: ["main"],
    digests: ["eef567d96d6ca6ba34c410cb42405fdcffaccfba333d5ba0f3e53049e3fecb1e"],
    probe: "dev/external/runtime/asynchronous.js",
    expected: "dev/external/runtime/asynchronous.expected",
    control: Corruption(file: "main", from: "(await pause(n)) * 2;", to: "(await pause(n)) * 3;"),
    portable: true,
  ),
  Fixture(
    name: "calltypes",
    directory: "dev/external/runtime/calltypes",
    files: ["main"],
    digests: ["e9d6f38289baa0e005c1f853ea06f808d9f2e31be5972313cb4fb4ac50afc651"],
    probe: "dev/external/runtime/calltypes.js",
    expected: "dev/external/runtime/calltypes.expected",
    control: Corruption(file: "main", from: "twice(21)", to: "twice(20)"),
    portable: true,
  ),
  Fixture(
    name: "regexes",
    directory: "dev/external/runtime/regexes",
    files: ["main"],
    digests: ["feee6576bedaa34a70f761ec463cf14b961434899ba8808a0f644712998b9e5f"],
    probe: "dev/external/runtime/regexes.js",
    expected: "dev/external/runtime/regexes.expected",
    control: Corruption(file: "main", from: "/no/", to: "/nu/"),
    portable: true,
  ),
  Fixture(
    name: "members",
    directory: "dev/external/runtime/members",
    files: ["main"],
    digests: ["df53c49aa6406442ef84ded4b31a3736081924bf893bedf9f7a59ef9ba034515"],
    probe: "dev/external/runtime/members.js",
    expected: "dev/external/runtime/members.expected",
    control: Corruption(file: "main", from: "this.count += by", to: "this.count -= by"),
    portable: true,
  ),
  Fixture(
    name: "genericarrows",
    directory: "dev/external/runtime/genericarrows",
    files: ["main"],
    digests: ["f47962432425531f6a6d97c897c95fc83852f723225e01bd7f01cd0a87d07164"],
    probe: "dev/external/runtime/genericarrows.js",
    expected: "dev/external/runtime/genericarrows.expected",
    control: Corruption(file: "main", from: "out.push(f(item))", to: "out.push(item)"),
    portable: true,
  ),
  Fixture(
    name: "quotedkeys",
    directory: "dev/external/runtime/quotedkeys",
    files: ["main"],
    digests: ["56fab32ade246a76e4bde33a32f1a066b8f84519767b9403b9571f7d820ba37b"],
    probe: "dev/external/runtime/quotedkeys.js",
    expected: "dev/external/runtime/quotedkeys.expected",
    control: Corruption(file: "main", from: "return x * 2;", to: "return x * 3;"),
    portable: true,
  ),
  Fixture(
    name: "accessors",
    directory: "dev/external/runtime/accessors",
    files: ["main"],
    digests: ["a2f41a39e33c9230014a4be74ebd88a9c0b0558ac7c2e3b16dcb55c26f9a435a"],
    probe: "dev/external/runtime/accessors.js",
    expected: "dev/external/runtime/accessors.expected",
    control: Corruption(file: "main", from: "return this.count * 2;", to: "return this.count * 3;"),
    portable: true,
  ),
  Fixture(
    name: "constructions",
    directory: "dev/external/runtime/constructions",
    files: ["main"],
    digests: ["94544d5d3de6d5d78106a5d8c86eb80fe892490334cf73332f48d68593e7dde2"],
    probe: "dev/external/runtime/constructions.js",
    expected: "dev/external/runtime/constructions.expected",
    control: Corruption(file: "main", from: "this.count += 1;", to: "this.count += 2;"),
    portable: true,
  ),
  Fixture(
    name: "ambient",
    directory: "dev/external/runtime/ambient",
    files: ["main"],
    digests: ["8d4267d739eaf5e67406fb2f36298f345e6b2310cb95b9b8023aa47ab948a78c"],
    probe: "dev/external/runtime/ambient.js",
    expected: "dev/external/runtime/ambient.expected",
    control: Corruption(file: "main", from: "shouted: shout(config.name)", to: "shouted: shout(label)"),
    portable: true,
    assets: ["config.json", "names.json"],
  ),
  Fixture(
    name: "scripts",
    directory: "dev/external/runtime/scripts",
    files: ["plain", "strict"],
    digests: ["1e92afafb09dd30e86db629ee60561de5519032310ce589883bc3a2a5c27fcb1", "2bb034d3cd0a903b03df9aec6790ae748ae5b3f4432ca5f154191d6ddd710179"],
    probe: "dev/external/runtime/scripts.js",
    expected: "dev/external/runtime/scripts.expected",
    control: Corruption(file: "plain", from: "left: twice(seed)", to: "left: seed"),
    portable: true,
  ),
  Fixture(
    name: "reexports",
    directory: "dev/external/runtime/reexports",
    files: ["values", "barrel", "main"],
    digests: ["87535df53cf25eaaae0ed7b66fee2af4336239c4fc696db2c0681311b04e800b", "df66afb9d37652bdfcd04f59f6fc5ad41dee9c6ae71913fc86aca3de4c79faff", "5a84c70a1a3ee20a3196a31fec300c866947ca119a17bf5ebb6d3a9d15bdc51f"],
    probe: "dev/external/runtime/reexports.js",
    expected: "dev/external/runtime/reexports.expected",
    control: Corruption(file: "values", from: "this.count += by;", to: "this.count -= by;"),
    reference: "dev/external/runtime/reexports/twin",
  ),
  Fixture(
    name: "forms",
    directory: "dev/external/runtime/forms",
    files: ["main"],
    digests: ["3ab585b008de9de4fa4af07cdfe43b6c2c3ccd4d0c1056d9b6fcc4f8e31826f4"],
    probe: "dev/external/runtime/forms.js",
    expected: "dev/external/runtime/forms.expected",
    control: Corruption(file: "main", from: "[a, b] = [b, a]", to: "[b, a] = [b, a]"),
    portable: true,
  ),
  Fixture(
    name: "lowered",
    directory: "dev/external/runtime/lowered",
    files: ["main"],
    digests: ["33545ea80eb92fd1cc2391aef3ebf1ab6a848182d69356abec279c4cd2f8001e"],
    probe: "dev/external/runtime/lowered.js",
    expected: "dev/external/runtime/lowered.expected",
    control: Corruption(file: "main", from: "this.y = y;", to: "this.y = x;"),
  ),
  Fixture(
    name: "templates",
    directory: "dev/external/runtime/templates",
    files: ["lf", "crlf"],
    digests: ["8c619ce58ef95e11efba4f24061aeee2be47ea12a7bdbd966a708bbd14d5cf35", "01690bc1be12a7891b38f86b441bb7c2b7d5ad3b5559cc1f350a8984d98fc54d"],
    probe: "dev/external/runtime/templates.js",
    expected: "dev/external/runtime/templates.expected",
  ),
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
    var named: Map[model.Parsed] = {}
    for index in range(fixture.files.len()) {
      let name = fixture.files[index]
      named[f"{name}.ts"] = parser.parse(model.Source(id: model.FileId(index), name: f"{name}.ts", text: fp"{fixture.directory}/{name}.ts".read_text()?))
    }
    let project = exports.Project(named)
    for index in range(fixture.files.len()) {
      let name = fixture.files[index]
      let source = fp"{fixture.directory}/{name}.ts"
      guard hash.sha256(source)?.hex() == fixture.digests[index] else {
        print f"{fixture.name}/{name}: source digest differs from the recorded fixture"
        exit 1
      }
      let text = source.read_text()?
      let parsed = named[f"{name}.ts"]
      exit 1 unless parsed.diagnostics.is_empty()
      let output = printer.emit(parsed, false, exports.proven_bindings(project, parsed))?
      original.write(fp"{name}.ts".require()?, if fixture.reference == "" { text } else { fp"{fixture.reference}/{name}.ts".read_text()? })
      emitted.write(fp"{name}.js".require()?, output.code)
      yield MapEntry(name: f"{fixture.name}/{name}", source: text, ...output)
    }
    for asset in fixture.assets {
      let text = fp"{fixture.directory}/{asset}".read_text()?
      original.write(fp"{asset}".require()?, text)
      emitted.write(fp"{asset}".require()?, text)
    }
    original.write(p"probe.js", probe.replace(".EXT", with: ".ts"))
    emitted.write(p"probe.js", probe.replace(".EXT", with: ".js"))
    let expected = fp"{fixture.expected}".read_text()?
    let source_run = run.capture --text --timeout=20s $bun --no-install fp"{original_root}/probe.js"
    guard source_run.status.ok and source_run.stdout == expected and source_run.stderr == "" else {
      print f"{fixture.name}: TypeScript source run (reference twin when given) differs from {fixture.expected}"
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
    if with_node and fixture.portable {
      let node_source = run.capture --text --timeout=20s $node fp"{original_root}/probe.js"
      guard node_source.status.ok and node_source.stdout == expected and node_source.stderr == "" else {
        print f"{fixture.name}: Node run of the TypeScript source differs from {fixture.expected}"
        print $node_source.stdout
        print $node_source.stderr
        exit 1
      }
      let node_emitted = run.capture --text --timeout=20s $node fp"{emitted_root}/probe.js"
      guard node_emitted.status.ok and node_emitted.stdout == expected and node_emitted.stderr == "" else {
        print f"{fixture.name}: Node run of the emitted JavaScript differs from {fixture.expected}"
        print $node_emitted.stdout
        print $node_emitted.stderr
        exit 1
      }
      print f"{fixture.name}: Node source and emitted runs match as well"
    }
    if let corruption = fixture.control {
      let intact = emitted.read_text(fp"{corruption.file}.js".require()?)?
      let broken = intact.replace(corruption.from, with: corruption.to)
      exit 1 if broken == intact
      emitted.write(fp"{corruption.file}.js".require()?, broken)
      let control = run.capture --text --timeout=20s $bun --no-install fp"{emitted_root}/probe.js"
      guard control.status.ok and control.stdout != expected else {
        print "negative control: a corrupted emit matched the expected output"
        exit 1
      }
      print f"{fixture.name}: corrupted emit control rejected"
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
