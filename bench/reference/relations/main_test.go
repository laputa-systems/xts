package main

import "testing"

func TestStructuralRelations(t *testing.T) {
    nodes := graph(100, 32)
    if !validGraph(nodes, 100, 32) { t.Fatal("constructed graph invalid") }
    cases := []struct { source, target int; want bool }{
        {13, 9, true}, {13, 10, false}, {13, 11, true}, {13, 12, false},
        {9, 11, true}, {11, 9, false}, {1, 9, true}, {8, 9, false},
    }
    for _, tc := range cases {
        got := related(nodes, tc.source, tc.target, make(map[pair]bool))
        if got != tc.want { t.Fatalf("related(%d,%d) = %v, want %v", tc.source, tc.target, got, tc.want) }
    }
}

func TestMutationsAreObserved(t *testing.T) {
    nodes := graph(100, 32)
    nodes[14].fields["value"] = 1
    if related(nodes, 13, 9, make(map[pair]bool)) { t.Fatal("accepted changed recursive sibling") }
    nodes = graph(100, 32)
    delete(nodes[13].fields, "next")
    if related(nodes, 13, 9, make(map[pair]bool)) { t.Fatal("accepted missing required field") }
    nodes = graph(100, 32)
    nodes[13].fields["next"] = len(nodes)
    if valid(nodes) { t.Fatal("accepted invalid graph edge") }
    nodes = graph(100, 32)
    nodes[13].fields["peer"] = 13
    if validGraph(nodes, 100, 32) { t.Fatal("accepted incorrect graph topology") }
    nodes = graph(100, 32)
    delete(nodes[13].fields, "value")
    nodes[13].fields["other"] = 0
    if validGraph(nodes, 100, 32) { t.Fatal("accepted renamed number field") }
}

func TestSnapshotsAndCounters(t *testing.T) {
    for _, mode := range []string{"random", "clustered"} {
        got, err := run(100, 32, mode, 25)
        if err != nil { t.Fatal(err) }
        if got.hits != 25 || got.misses != 25 || got.errors != 12 { t.Fatalf("%s: %+v", mode, got) }
    }
    if _, err := run(101, 32, "random", 1); err == nil { t.Fatal("accepted odd graph") }
    if _, err := run(100, 32, "other", 1); err == nil { t.Fatal("accepted unknown pattern") }
}
