exit 2 unless args.len() == 2 and args[0] in ["1", "16", "64"] and args[1] in ["valid", "mismatch"]
let groups = args[0] as Int
const width = 8
for group in range(groups) {
  let base = group * width
  for offset in range(width) {
    let index = base + offset
    let next = base + (offset + 1) % width
    let payload = if args[1] == "mismatch" and offset == width - 1 { "string" } else { "number" }
    print f"interface Source{index} {{ next: Source{next}; value: number }}"
    print f"interface Target{index} {{ next: Target{next}; value: {payload} }}"
  }
  print f"declare const source{base}: Source{base};"
  print f"const result{base}: Target{base} = source{base};"
}
