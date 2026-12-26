##! Spelling suggestions for unresolved identifiers from tsgo core.GetSpellingSuggestionForStrings.
use src.scanner.scanner

pure scalars(text: Str) -> List[Str] {
  collect {
    var i = 0
    while i < text.byte_len() {
      let c = scanner.scalar(text, i)
      yield c
      i += c.byte_len()
    }
  }
}

pure same_fold(left: Str, right: Str) -> Bool {
  let a = scalars(left)
  let b = scalars(right)
  return false when a.len() != b.len()
  var i = 0
  while i < a.len() {
    guard a[i].lower() == b[i].lower() else { return false }
    i += 1
  }
  true
}

pure lex_less(left: Str, right: Str) -> Bool {
  let limit = if left.byte_len() < right.byte_len() { left.byte_len() } else { right.byte_len() }
  var i = 0
  while i < limit {
    let a = left.byte_at(i) ?? 0
    let b = right.byte_at(i) ?? 0
    return true when a < b
    return false when a > b
    i += 1
  }
  left.byte_len() < right.byte_len()
}

pure scaled_distance(first: List[Str], second: List[Str], maximum: Int) -> Int? {
  let m = first.len()
  let n = second.len()
  let difference = if m > n { m - n } else { n - m }
  return null when difference > maximum
  var previous: List[Int] = [j * 10 for j in range(n + 1)]
  var current: List[Int] = [0 for j in range(n + 1)]
  var i = 1
  while i <= m {
    current[0] = i * 10
    let a = first[i - 1]
    var j = 1
    while j <= n {
      let b = second[j - 1]
      var diagonal = previous[j - 1]
      if a != b {
        if a.lower() == b.lower() { diagonal += 1 } else { diagonal += 20 }
      }
      let deletion = previous[j] + 10
      let insertion = current[j - 1] + 10
      var value = diagonal
      if deletion < value { value = deletion }
      if insertion < value { value = insertion }
      current[j] = value
      j += 1
    }
    let swap = previous
    previous = current
    current = swap
    i += 1
  }
  let result = previous[n]
  return null when result > maximum
  result
}

## Closest candidate name within tsc's length and Levenshtein bounds.
export pure closest(name: Str, candidates: List[Str]) -> Str? {
  return null when name == ""
  let runes = scalars(name)
  let length = runes.len()
  let ratio = length * 34 / 100
  let maximum_difference = if ratio > 2 { ratio } else { 2 }
  let initial_limit = length * 4 / 10 * 10 + 9
  var best_distance = initial_limit
  var best = null
  for candidate in candidates {
    continue when candidate == "" or candidate == name
    let candidate_runes = scalars(candidate)
    let candidate_length = candidate_runes.len()
    let max_length = if candidate_length > length { candidate_length } else { length }
    let min_length = if candidate_length < length { candidate_length } else { length }
    continue when max_length - min_length > maximum_difference
    continue when candidate.byte_len() < 3 and ! same_fold(candidate, name)
    guard let distance = scaled_distance(runes, candidate_runes, best_distance) else { continue }
    if distance < best_distance or best == null or (distance == best_distance and lex_less(candidate, best ?? candidate)) {
      best_distance = distance
      best = candidate
    }
  }
  best
}
