##! Spelling suggestions for unresolved identifiers from tsrs 6afe1493 core::get_spelling_suggestion_for_strings.
pure ascii_lower(byte: Int) -> Int {
  if byte >= 65 and byte <= 90 { byte + 32 } else { byte }
}

pure same_fold(left: Str, right: Str) -> Bool {
  return false when left.byte_len() != right.byte_len()
  var i = 0
  while i < left.byte_len() {
    guard ascii_lower(left.byte_at(i) ?? -1) == ascii_lower(right.byte_at(i) ?? -1) else { return false }
    i += 1
  }
  true
}

pure has_non_ascii(text: Str) -> Bool {
  var i = 0
  while i < text.byte_len() {
    return true when (text.byte_at(i) ?? 0) >= 128
    i += 1
  }
  false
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

pure scaled_distance(first: Str, second: Str, maximum: Int) -> Int? {
  let m = first.byte_len()
  let n = second.byte_len()
  let difference = if m > n { m - n } else { n - m }
  return null when difference > maximum
  var previous: List[Int] = [j * 10 for j in range(n + 1)]
  var current: List[Int] = [0 for j in range(n + 1)]
  var i = 1
  while i <= m {
    current[0] = i * 10
    let a = first.byte_at(i - 1) ?? -1
    var j = 1
    while j <= n {
      let b = second.byte_at(j - 1) ?? -1
      var diagonal = previous[j - 1]
      if a != b {
        if ascii_lower(a) == ascii_lower(b) { diagonal += 1 } else { diagonal += 20 }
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
  let length = name.byte_len()
  let ratio = length * 34 / 100
  let maximum_difference = if ratio > 2 { ratio } else { 2 }
  let initial_limit = length * 4 / 10 * 10 + 9
  var best_distance = initial_limit
  var best = null
  for candidate in candidates {
    continue when candidate == "" or candidate == name
    let candidate_length = candidate.byte_len()
    let max_length = if candidate_length > length { candidate_length } else { length }
    let min_length = if candidate_length < length { candidate_length } else { length }
    continue when max_length - min_length > maximum_difference
    continue when candidate_length < 3 and ! same_fold(candidate, name)
    continue when has_non_ascii(name) or has_non_ascii(candidate)
    guard let distance = scaled_distance(name, candidate, best_distance) else { continue }
    if distance < best_distance or best == null or (distance == best_distance and lex_less(candidate, best ?? candidate)) {
      best_distance = distance
      best = candidate
    }
  }
  best
}
