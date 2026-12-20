type Member = {name: Str, target: Int}
type Snapshot = {members: Map[List[Member]]}

pure read(snapshot: Snapshot?, count: Int, inline: Bool) -> Int {
  return -1 when snapshot == null
  let members = snapshot.members
  var total = 0
  for i in range(count) {
    let key = f"{i % 32}"
    if inline {
      total += (snapshot.members.get(key) ?? [])[0].target
    } else {
      total += (members.get(key) ?? [])[0].target
    }
  }
  total
}

pure direct(snapshot: Snapshot, count: Int) -> Int {
  var total = 0
  for i in range(count) {
    let key = f"{i % 32}"
    total += (snapshot.members.get(key) ?? [])[0].target
  }
  total
}

exit 2 unless args.len() == 2 and args[0] in ["32", "256", "1024"] and args[1] in ["field", "local", "direct"]
let width = args[0] as Int
let rows = {[f"{i}"]: [Member("next", i), Member("data", 0)] for i in range(width)}
let snapshot = Snapshot(rows)
let result = if args[1] == "direct" { direct(snapshot, 2048) } else { read(snapshot, 2048, args[1] == "field") }
exit 1 unless result == 31744 and read(null, 1, true) == -1
print $result
