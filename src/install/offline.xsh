##! Offline installation of the supported two-package fixture.
## One script-free registry entry and its expected digest.
export type Package = {name: Str, version: Str, dependency: Str, source: Str, sha256: Str, scripts: Bool}

## Installation outcome for the supported fixture.
export enum Outcome { Installed, Unsupported, Integrity }

## Construct the supported registry.
export pure fixture() -> List[Package] {
  [
    Package(
      name: "alpha",
      version: "1.0.0",
      dependency: "beta@1.0.0",
      source: "module.exports = require(\"beta\");\n",
      sha256: "98698099b232413e1250ceb066fc4f283a2f1d23bbf04707c932a06e09f9e20f",
      scripts: false,
    ),
    Package(
      name: "beta",
      version: "1.0.0",
      dependency: "",
      source: "module.exports = 42;\n",
      sha256: "1737ef29ba647e558b55fccbdaebad1b5737bc2528f166d42d062e240a25c766",
      scripts: false,
    ),
  ]
}

## Verify cache entries before materializing packages.
export proc install(
  root: Path,
  registry: List[Package],
  name: Str,
  version: Str,
) [fs, error] -> Result[Outcome, Error] {
  return .Unsupported when name != "alpha" or version != "1.0.0" or registry.len() != 2
  let alpha = registry[0]
  let beta = registry[1]
  if alpha.name != "alpha" or alpha.version != "1.0.0" or alpha.dependency != "beta@1.0.0" or alpha.scripts {
    return .Unsupported
  }

  if beta.name != "beta" or beta.version != "1.0.0" or beta.dependency != "" or beta.scripts { return .Unsupported }
  let cache = fp"{root}/cache"
  cache.mkdir()
  var verified: Map[Str] = {}
  for package in registry {
    let file = fp"{cache}/{package.name}-{package.version}"
    if ! file.exists() {
      guard bytes.from_text(package.source).sha256().hex() == package.sha256 else { return .Integrity }
      file.write(package.source)
    }

    let content = file.read_text()?
    guard bytes.from_text(content).sha256().hex() == package.sha256 else { return .Integrity }
    verified[package.name] = content
  }

  for package in registry {
    let dir = fp"{root}/node_modules/{package.name}"
    dir.mkdir()
    let source = verified.get(package.name)?
    fp"{dir}/index.js".write(source)
  }

  .Installed
}
