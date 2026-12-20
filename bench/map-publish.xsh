enum Matrix { Rows(Map[Map[Int]]) }

pure update(matrix: Matrix, row: Str, column: Str) -> Result[Matrix] {
  match matrix {
    Rows(previous) => {
      var rows = previous
      var values = rows.get(row)?
      values[column] = values.get(column)? + 1
      rows[row] = values
      Ok(Rows(rows))
    }
  }
}

exit 2 unless args.len() == 2 and args[0] in ["32", "256"] and args[1] in ["0", "2000"]
let width = args[0] as Int
let steps = args[1] as Int
var rows: Map[Map[Int]] = {[f"{i}"]: {[f"{j}"]: 0 for j in range(width)} for i in range(32)}
let original = rows
var seed = 17
for _ in range(steps) {
  seed = seed * 48271 % 2147483647
  let row = f"{seed % 32}"
  let column = f"{seed / 32 % width}"
  let snapshot = rows
  let old = (rows.get(row)?).get(column)?
  if let Rows(next) = update(Rows(rows), row, column)? { rows = next }
  exit 1 unless (rows.get(row)?).get(column)? == old + 1
  exit 1 unless (snapshot.get(row)?).get(column)? == old
  exit 1 unless (original.get(row)?).get(column)? == 0
}
var total = 0
for {value: values} in rows {
  for {value: count} in values { total += count }
}
exit 1 unless total == steps
print $total
