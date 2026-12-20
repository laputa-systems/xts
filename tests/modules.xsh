use src.build.modules

let graph = [
  modules.GraphModule(name: "main", values: [modules.Value("same", 1)], imports: [modules.Import(local: "left", module: "barrel", name: "answer"), modules.Import(local: "right", module: "other", name: "answer")], exports: [], prints: ["left", "right", "same"], unsupported_effect: false),
  modules.GraphModule(name: "barrel", values: [], imports: [modules.Import(local: "reexport", module: "other", name: "answer")], exports: [modules.Export(name: "answer", local: "reexport")], prints: [], unsupported_effect: false),
  modules.GraphModule(name: "other", values: [modules.Value("same", 42)], imports: [modules.Import(local: "cycle", module: "main", name: "local")], exports: [modules.Export(name: "answer", local: "same")], prints: [], unsupported_effect: false),
]
var cycle = graph
cycle[0].exports = [modules.Export(name: "local", local: "same")]
let result = modules.link(cycle, "main")
exit 1 unless result.status == .Linked
if args == ["emit"] {
  print $result.code
  exit 0
}
exit 2 unless result.code == "const m0_0 = 1;\nconst m2_0 = 42;\nconsole.log(m2_0);\nconsole.log(m2_0);\nconsole.log(m0_0);\n"
exit 3 unless modules.link(cycle, "main") == result
var effect = cycle
effect[1].unsupported_effect = true
exit 4 unless modules.link(effect, "main").status == .Unsupported
var missing = cycle
missing[1].imports[0].name = "absent"
exit 5 unless modules.link(missing, "main").status == .Invalid
var ambiguous = cycle
ambiguous[2].exports += [modules.Export(name: "answer", local: "same")]
exit 6 unless modules.link(ambiguous, "main").status == .Invalid
var recursive = cycle
recursive[1].imports[0].module = "barrel"
exit 7 unless modules.link(recursive, "main").status == .Invalid
var collision = cycle
collision[1].imports[0].local = "right"
collision[1].exports[0].local = "right"
collision[0].imports[1] = modules.Import(local: "right", module: "main", name: "local")
exit 8 unless modules.link(collision, "main").code == "const m0_0 = 1;\nconst m2_0 = 42;\nconsole.log(m2_0);\nconsole.log(m0_0);\nconsole.log(m0_0);\n"
print "module graph tests passed"
