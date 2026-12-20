package main

import (
    "fmt"
    "os"
    "strconv"
)

type valueType uint8

const (
    numberType valueType = iota
    stringType
)

type record struct {
    value valueType
    next *record
}

type pair struct { source, target *record }

type counts struct {
    aliases, inferences, alternatives, visits, misses, hits, diagnostics, checksum int
}

func related(source, target *record, seen map[pair]bool, c *counts) bool {
    c.visits++
    p := pair{source, target}
    if seen[p] { return true }
    seen[p] = true
    return source.value == target.value && related(source.next, target.next, seen, c)
}

func evaluate(n int) counts {
    var c counts
    aliases := map[string]string{"id": "identity"}
    members := make(map[int]valueType, 100)
    snapshots := make([]map[int]valueType, 0, n/100)
    for i := 0; i < n; i++ {
        if aliases["id"] != "identity" { panic("unresolved alias") }
        c.aliases++
        inferred := numberType
        if i % 2 != 0 { inferred = stringType }
        c.inferences++
        accepted := false
        for _, option := range []valueType{numberType, stringType} {
            c.alternatives++
            if inferred == option { accepted = true; break }
        }
        if !accepted { panic("union mismatch") }
        for j := 0; j < 2; j++ {
            _, ok := members[i]
            if ok { c.hits++ } else { members[i] = inferred; c.misses++ }
        }
        source := &record{value: members[i]}
        target := &record{value: inferred}
        source.next, target.next = source, target
        if !related(source, target, make(map[pair]bool), &c) { panic("recursive relation mismatch") }
        if inferred != numberType {
            c.diagnostics++
            c.checksum = (c.checksum * 31 + i) % 1000000007
        }
        if (i + 1) % 100 == 0 {
            snapshots = append(snapshots, members)
            members = make(map[int]valueType, 100)
        }
    }
    if len(snapshots) != n/100 || (len(snapshots) > 0 && snapshots[0][99] != stringType) { panic("snapshot mismatch") }
    return c
}

func main() {
    if len(os.Args) != 2 { fmt.Fprintln(os.Stderr, "expected positive node count divisible by 1000"); os.Exit(2) }
    n, err := strconv.Atoi(os.Args[1])
    if err != nil || n <= 0 || n % 1000 != 0 { fmt.Fprintln(os.Stderr, "expected positive node count divisible by 1000"); os.Exit(2) }
    c := evaluate(n)
    fmt.Printf("%d %d %d %d %d %d %d %d %d\n", n, c.aliases, c.inferences, c.alternatives, c.visits, c.misses, c.hits, c.diagnostics, c.checksum)
}
