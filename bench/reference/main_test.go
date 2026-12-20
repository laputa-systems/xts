package main

import "testing"

func TestFixture(t *testing.T) {
    got := evaluate(4)
    want := (counts{4, 4, 6, 8, 4, 4, 2, 34})
    if got != want { t.Fatalf("got %+v, want %+v", got, want) }
}

func TestRecursiveRelationRejectsDifferentMembers(t *testing.T) {
    a, b := &record{value: numberType}, &record{value: stringType}
    a.next, b.next = a, b
    var c counts
    if related(a, b, make(map[pair]bool), &c) { t.Fatal("accepted unequal members") }
}
