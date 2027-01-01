##! ECMAScript line starts and UTF-16 positions, following tsrs_core::compute_ecma_line_starts.
use src.core.model

## Zero-based source coordinates at a UTF-8 byte boundary.
export type Position = {offset: Int, line: Int, column: Int}

## The start of a source file.
export const origin = Position(offset: 0, line: 0, column: 0)

## Byte offsets of every line start of a source whose only line break is "\n", computed once per
## source. Text that also breaks on a bare carriage return or a Unicode line separator keeps the
## byte walk in `locate_lines`.
export type LineStarts = {starts: List[Int], clean: Bool}

pure boundary(text: Str, index: Int) -> Bool {
  let byte = text.byte_at(index) ?? -1
  byte < 128 or byte >= 192
}

## Byte offsets of every line start of a text whose only line break is "\n".
export pure line_starts(text: Str) -> LineStarts {
  if "\r" in text or "\u{2028}" in text or "\u{2029}" in text { return LineStarts([], false) }
  var starts = [0]
  var offset = 0
  var next = text.find("\n", offset)
  while true {
    guard let found = next else { break }
    offset = found + 1
    starts += [offset]
    next = text.find("\n", offset)
  }
  LineStarts(starts, true)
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

## `locate` with the line table of `text` from `line_starts`: the line index advances over the table
## instead of walking every byte from `prior.offset`, and the column counts the bytes of the span's
## own line only. Text with other line breaks takes `locate`.
export pure locate_lines(text: Str, lines: LineStarts, span: model.Span, prior: Position = origin) -> Position? {
  guard lines.clean else { return locate(text, span, prior) }
  return null when span.start < prior.offset or span.end < span.start or span.end > text.byte_len()
  return null unless boundary(text, span.start) and boundary(text, span.end)
  let starts = lines.starts
  var index = prior.line
  if index >= starts.len() { index = starts.len() - 1 }
  if index < 0 { index = 0 }
  while index + 1 < starts.len() and starts[index + 1] <= span.start {
    index += 1
  }
  var offset = starts[index]
  # tsc strips a leading byte-order mark from the text it parses, so it takes no column.
  if offset == 0 and span.start > 0 and text.byte_at(0) == 239 and text.byte_at(1) == 187 and (text.byte_at(2) ?? -1) == 191 {
    offset = 3
  }
  var column = 0
  var at = offset
  while at < span.start {
    let b = text.byte_at(at) ?? -1
    if b >= 240 {
      column += 2
    } else if b < 128 or b >= 192 {
      column += 1
    }
    at += 1
  }
  Position(offset: span.start, line: index, column:)
}
