##! Encode version-3 source maps for one emitted file or a linked bundle.

# One character per base64 VLQ digit, so a digit is a table read rather than a slice of the alphabet.
const vlq_chars = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "+", "/"]

pure vlq(delta: Int) -> Str {
  var n = delta * 2
  if n < 0 { n = 1 - n }
  return vlq_chars[n] when n < 32
  let low = vlq_chars[n % 32 + 32]
  n = n / 32
  return low + vlq_chars[n] when n < 32
  let mid = vlq_chars[n % 32 + 32]
  n = n / 32
  var encoded = low + mid
  while n > 0 {
    var digit = n % 32
    n = n / 32
    if n > 0 { digit += 32 }
    encoded += vlq_chars[digit]
  }
  encoded
}

## The zero-based source line and UTF-16 column that one generated line stands for.
export type Anchor = {line: Int, column: Int}

## One generated line's source: a slot in the map's sources list and its zero-based line and UTF-16 column.
export type Placement = {source: Int, line: Int, column: Int}

## The mappings field for one source: one segment per generated line at generated column zero, in the source order of the anchors.
export pure encode_anchors(anchors: List[Anchor]) -> Str {
  var encoded = ""
  var line = 0
  var column = 0
  for index in range(anchors.len()) {
    if index > 0 { encoded += ";" }
    let anchor = anchors[index]
    encoded += "AA" + vlq(anchor.line - line) + vlq(anchor.column - column)
    line = anchor.line
    column = anchor.column
  }
  encoded
}

## The mappings field for generated lines that may stand for different sources, or for none: null leaves that generated line unmapped.
export pure encode(placements: List[Placement?]) -> Str {
  var encoded = ""
  var source = 0
  var line = 0
  var column = 0
  for index in range(placements.len()) {
    if index > 0 { encoded += ";" }
    guard let placed = placements[index] else { continue }
    encoded += "A" + vlq(placed.source - source) + vlq(placed.line - line) + vlq(placed.column - column)
    source = placed.source
    line = placed.line
    column = placed.column
  }
  encoded
}

## The version-3 map text for one emitted file and its mappings, with the fields tsc writes and no others.
export pure document(file: Str, sources: List[Str], mappings: Str) -> Result[Str, Error] {
  let names: List[Str] = []
  json.encode(
    {version: 3, file: file, sources: sources, names: names, mappings: mappings},
    field_order: ["version", "file", "sources", "names", "mappings"],
  )
}

## The line that ends emitted JavaScript and names its map beside it, as tsc writes it.
export pure trailer(file: Str) -> Str {
  "//# sourceMappingURL=" + file + ".map"
}

pure parts(text: Str) -> List[Str] {
  [part for part in text.split("/") if part != "" and part != "."]
}

## The relative path from the directory holding a map to one of its sources, as tsc writes sources. Both paths are slash-separated and anchored the same way.
export pure relative(from_dir: Str, to: Str) -> Str {
  let from_parts = parts(from_dir)
  let to_parts = parts(to)
  var common = 0
  while common < from_parts.len() and common < to_parts.len() and from_parts[common] == to_parts[common] { common += 1 }
  let up = [".." for _ in range(from_parts.len() - common)]
  let rest = to_parts[common..]
  let joined = (up + rest).join("/")
  return "." when joined == ""
  joined
}
