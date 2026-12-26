##! ECMAScript line starts and UTF-16 positions, following tsrs_core::compute_ecma_line_starts.
use src.core.model

## Zero-based source coordinates at a UTF-8 byte boundary.
export type Position = {offset: Int, line: Int, column: Int}

## The start of a source file.
export const origin = Position(offset: 0, line: 0, column: 0)

pure boundary(text: Str, index: Int) -> Bool {
  let byte = text.byte_at(index) ?? -1
  byte < 128 or byte >= 192
}

## Advance to a span's start in the same source. Reject reversed, out-of-bounds or split spans.
export pure locate(text: Str, span: model.Span, prior: Position = origin) -> Position? {
  return null when span.start < prior.offset or span.end < span.start or span.end > text.byte_len()
  return null unless boundary(text, span.start) and boundary(text, span.end)
  var offset = prior.offset
  var line = prior.line
  var column = prior.column
  while offset < span.start {
    let b = text.byte_at(offset) ?? -1
    # tsc strips a leading byte-order mark from the text it parses, so it takes no column.
    if offset == 0 and b == 239 and text.byte_at(1) == 187 and (text.byte_at(2) ?? -1) == 191 {
      offset += 1
      continue
    }
    if b == 10 or (b == 13 and text.byte_at(offset + 1) != 10) {
      line += 1
      column = 0
    } else if b == 226 and text.byte_at(offset + 1) == 128 and (text.byte_at(offset + 2) ?? -1) in [168, 169] {
      line += 1
      column = 0
      offset += 2
    } else if b >= 240 {
      column += 2
    } else if b < 128 or b >= 192 {
      column += 1
    }
    offset += 1
  }
  Position(offset:, line:, column:)
}
