package main

import (
    "fmt"
    "os"
    "strconv"
)

type kind uint8

const (
    number kind = iota
    text
    boolean
    object
    union
)

type node struct {
    kind kind
    fields map[string]int
    choices []int
}

type pair struct { source, target int }

type assignment struct {
    source, target int
    cached bool
    accepted bool
}

type counts struct { hits, misses, errors, checksum int }

func graph(size, width int) []node {
    nodes := []node{
        {kind: number}, {kind: text},
        {kind: object, fields: map[string]int{"next": 3, "value": 0}},
        {kind: object, fields: map[string]int{"next": 2, "value": 0}},
        {kind: object, fields: map[string]int{"next": 5, "value": 0}},
        {kind: object, fields: map[string]int{"next": 4, "value": 0}},
        {kind: object, fields: map[string]int{"next": 7, "value": 0}},
        {kind: object, fields: map[string]int{"next": 6, "value": 1}},
        {kind: boolean},
        {kind: union, choices: []int{1, 4}},
        {kind: union, choices: []int{1, 6}},
        {kind: union, choices: []int{8, 1, 4}},
        {kind: union, choices: []int{8, 1, 6}},
    }
    for i := 0; i < size; i++ {
        other := i + 1
        if i % 2 == 1 { other = i - 1 }
        nodes = append(nodes, node{kind: object, fields: map[string]int{
            "next": 13 + other, "value": 0, "peer": 13 + (i + width) % size,
        }})
    }
    return nodes
}

func valid(nodes []node) bool {
    for _, n := range nodes {
        if n.kind > union { return false }
        if n.kind == object && n.fields == nil { return false }
        if n.kind == union && len(n.choices) == 0 { return false }
        for _, id := range n.fields { if id < 0 || id >= len(nodes) { return false } }
        for _, id := range n.choices { if id < 0 || id >= len(nodes) { return false } }
    }
    return true
}

func validGraph(nodes []node, size, width int) bool {
    if len(nodes) != size + 13 || !valid(nodes) { return false }
    for i := 0; i < size; i++ {
        expectedNext := i + 1
        if i % 2 == 1 { expectedNext = i - 1 }
        n := nodes[13 + i]
        value, present := n.fields["value"]
        if n.kind != object || len(n.fields) != 3 || !present || value != 0 || n.fields["next"] != 13 + expectedNext || n.fields["peer"] != 13 + (i + width) % size { return false }
    }
    return true
}

func related(nodes []node, source, target int, active map[pair]bool) bool {
    if source < 0 || target < 0 || source >= len(nodes) || target >= len(nodes) { return false }
    if source == target { return true }
    s, t := nodes[source], nodes[target]
    if s.kind == union {
        for _, part := range s.choices { if !related(nodes, part, target, active) { return false } }
        return true
    }
    if t.kind == union {
        for _, option := range t.choices { if related(nodes, source, option, active) { return true } }
        return false
    }
    if s.kind != object || t.kind != object { return false }
    p := pair{source, target}
    if active[p] { return true }
    active[p] = true
    defer delete(active, p)
    for name, required := range t.fields {
        member, ok := s.fields[name]
        if !ok || !related(nodes, member, required, active) { return false }
    }
    return true
}

func seed(index int) assignment { return assignment{source: 13 + index, target: 9 + index % 4} }

func run(size, width int, mode string, steps int) (counts, error) {
    var c counts
    if size <= 0 || size % 2 != 0 || width <= 0 || width >= size || steps < 0 || (mode != "random" && mode != "clustered") { return c, fmt.Errorf("invalid arguments") }
    nodes := graph(size, width)
    if !validGraph(nodes, size, width) { return c, fmt.Errorf("invalid graph") }
    initial := make([]assignment, size)
    for i := range initial { initial[i] = seed(i) }
    current := append([]assignment(nil), initial...)
    seedValue, base := int64(17), 0
    for step := 0; step < steps; step++ {
        seedValue = seedValue * 48271 % 2147483647
        if step % 8 == 0 { base = int(seedValue % int64(size)) }
        index := int(seedValue % int64(size))
        if mode == "clustered" { index = (base + step % 8) % size }
        sibling := index % width
        if index < width { sibling = size - 1 }
        snapshot := current
        prior, independent := snapshot[index], snapshot[sibling]
        current = append([]assignment(nil), current...)
        current[index] = assignment{source: 13 + index, target: 9 + step % 4}
        for attempt := 0; attempt < 2; attempt++ {
            item := current[index]
            if item.cached != (attempt == 1) { return c, fmt.Errorf("cache mismatch at step %d", step) }
            if item.cached {
                c.hits++
            } else {
                c.misses++
                item.accepted = related(nodes, item.source, item.target, make(map[pair]bool))
                item.cached = true
                current = append([]assignment(nil), current...)
                current[index] = item
                if !item.accepted { c.errors++; c.checksum = (c.checksum * 31 + index) % 1000000007 }
            }
        }
        if snapshot[index] != prior || current[sibling] != independent || initial[index] != seed(index) { return c, fmt.Errorf("snapshot mismatch") }
    }
    if initial[size-1] != seed(size-1) { return c, fmt.Errorf("initial mismatch") }
    return c, nil
}

func main() {
    if len(os.Args) != 6 || os.Args[5] != "graph" { fmt.Fprintln(os.Stderr, "usage: relations SIZE WIDTH random|clustered STEPS graph"); os.Exit(2) }
    size, e1 := strconv.Atoi(os.Args[1])
    width, e2 := strconv.Atoi(os.Args[2])
    steps, e3 := strconv.Atoi(os.Args[4])
    if e1 != nil || e2 != nil || e3 != nil { fmt.Fprintln(os.Stderr, "invalid number"); os.Exit(2) }
    result, err := run(size, width, os.Args[3], steps)
    if err != nil { fmt.Fprintln(os.Stderr, err); os.Exit(2) }
    fmt.Printf("%d %d %s %d %d %d %d %d\n", size, width, os.Args[3], steps, result.hits, result.misses, result.errors, result.checksum)
}
