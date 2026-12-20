use src.install.offline

let root = p".work/tmp/install-test"
root.remove()?
root.mkdir(parents: true)?
let registry = offline.fixture()
exit 1 unless offline.install(root, registry, "alpha", "1.0.0")? == .Installed
exit 2 unless fp"{root}/node_modules/alpha/index.js".read_text()? == "module.exports = require(\"beta\");\n"
exit 3 unless fp"{root}/node_modules/beta/index.js".read_text()? == "module.exports = 42;\n"
fp"{root}/node_modules".remove()?
exit 4 unless offline.install(root, registry, "alpha", "1.0.0")? == .Installed
exit 5 unless fp"{root}/node_modules/beta/index.js".read_text()? == "module.exports = 42;\n"
fp"{root}/cache/beta-1.0.0".write("corrupt")?
fp"{root}/node_modules".remove()?
exit 6 unless offline.install(root, registry, "alpha", "1.0.0")? == .Integrity
exit 7 if fp"{root}/node_modules/alpha/index.js".exists()?
exit 8 unless offline.install(root, registry, "alpha", "2.0.0")? == .Unsupported
exit 9 unless offline.install(root, registry, "../escape", "1.0.0")? == .Unsupported
var scripts = registry
scripts[0].scripts = true
exit 10 unless offline.install(root, scripts, "alpha", "1.0.0")? == .Unsupported
var dependency = registry
dependency[0].dependency = "beta@2.0.0"
exit 11 unless offline.install(root, dependency, "alpha", "1.0.0")? == .Unsupported
fp"{root}/cache".remove()?
var corrupt = registry
corrupt[0].source = "corrupt"
exit 12 unless offline.install(root, corrupt, "alpha", "1.0.0")? == .Integrity
print "offline install: cold, warm, corruption, unsupported passed"
