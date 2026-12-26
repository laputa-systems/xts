##! Seeded held-out differential generator CLI: writes the cases and manifest for dev/differential/run.
##!
##! usage: xsh dev/differential/generate.xsh -- SEED COUNT OUTDIR

use dev.differential.generator

type ManifestCase = {id: Str, template: Str, file: Str, kind: Str, mutations: List[Str]}
type Manifest = {seed: Int, count: Int, generator: Str, generator_sha256: Str, script_sha256: Str, cases: List[ManifestCase]}
type CandidateUnit = {name: Str, kind: Str}
type CandidateCase = {id: Str, units: List[CandidateUnit]}

guard args.len() == 3 else {
  print "usage: xsh dev/differential/generate.xsh -- SEED COUNT OUTDIR"
  exit 2
}
let seed = args[0].parse_int() ?? -1
let count = args[1].parse_int() ?? -1
guard seed >= 0 and count > 0 and count <= 9999 else {
  print "usage: xsh dev/differential/generate.xsh -- SEED COUNT OUTDIR  (SEED >= 0, 1 <= COUNT <= 9999)"
  exit 2
}
let outdir = fp"{args[2]}"
outdir.mkdir()

let records = generator.generate(seed, count)
var manifest_cases: List[ManifestCase] = []
var candidate_cases: List[CandidateCase] = []
for record in records {
  fp"{outdir}/cases/{record.id}/src".mkdir()
  fp"{outdir}/cases/{record.id}/src/{record.file}".write_atomic(record.code)
  manifest_cases += [ManifestCase(id: record.id, template: record.template, file: record.file, kind: record.kind, mutations: record.mutations)]
  candidate_cases += [CandidateCase(record.id, [CandidateUnit(name: record.file, kind: record.kind)])]
}
fp"{outdir}/cases.json".write_atomic(json.encode(candidate_cases)? + "\n")
let digest = hash.sha256(p"dev/differential/generator.xsh")?.hex()
let script_digest = hash.sha256(p"dev/differential/generate.xsh")?.hex()
let manifest = Manifest(seed:, count:, generator: "dev/differential/generator.xsh", generator_sha256: digest, script_sha256: script_digest, cases: manifest_cases)
fp"{outdir}/manifest.json".write_atomic(json.encode(manifest)? + "\n")
print f"generated {count} cases seed={seed} generator_sha256={digest} script_sha256={script_digest} out={outdir}"
