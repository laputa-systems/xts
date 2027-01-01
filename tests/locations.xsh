use src.core.locations
use src.core.model

## `locate_lines` agrees with the byte walk on every span boundary, sequentially and from origin.
pure check(text: Str, clean: Bool) {
  let lines = locations.line_starts(text)
  assert lines.clean == clean
  var prior = locations.origin
  var offset = 0
  while offset <= text.byte_len() {
    let span = model.Span(start: offset, end: offset)
    let slow = locations.locate(text, span, prior)
    let fast = locations.locate_lines(text, lines, span, prior)
    assert if let expected = slow {
      if let actual = fast {
        actual.offset == expected.offset and actual.line == expected.line and actual.column == expected.column
      } else {
        false
      }
    } else {
      fast == null
    }
    let from_origin = locations.locate(text, span)
    let from_origin_fast = locations.locate_lines(text, lines, span)
    assert if let expected = from_origin {
      if let actual = from_origin_fast {
        actual.offset == expected.offset and actual.line == expected.line and actual.column == expected.column
      } else {
        false
      }
    } else {
      from_origin_fast == null
    }
    if let advanced = slow { prior = advanced }
    offset += 1
  }
}

## Locate lines matches the byte walk for a sequential render loop with a carried prior.
pure check_sequence(text: Str, spans: List[Int]) {
  let lines = locations.line_starts(text)
  var prior = locations.origin
  for start in spans {
    let span = model.Span(start:, end: start)
    let slow = locations.locate(text, span, prior)
    let fast = locations.locate_lines(text, lines, span, prior)
    assert if let expected = slow {
      if let actual = fast {
        actual.line == expected.line and actual.column == expected.column and actual.offset == expected.offset
      } else {
        false
      }
    } else {
      false
    }
    if let advanced = slow { prior = advanced }
  }
}

check("", true)
check("one line", true)
check("a\nb\nc", true)
check("a\nb\nc\n", true)
check("\n\n\n", true)
check("export {}\n", true)
check("héllo wörld\n❯\n한국어\n", true)
check("😀x\n😀😀y\n", true)
check("\u{feff}first\nsecond\n", true)
check("a\r\nb\r\nc\n", false)
check("a\rb\rc", false)
check("a\u{2028}b\u{2029}c", false)
check("😀\r\nx", false)

check_sequence("const a = 1;\nconst b = 2;\nexport { a, b };\n", [0, 4, 6, 13, 17, 26, 39])
check_sequence("\u{feff}let x = 1;\n", [3, 4, 8, 12, 13])
check_sequence("a\r\nb\r\nc", [0, 3, 6])
check_sequence("a\u{2028}b", [0, 4])

print "location tests passed"
