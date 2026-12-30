use src.checker.environment
use src.core.model
use src.parser.parser

const fixture = r"""
/// <reference lib="es5" />
// declare var commentedOut: number;
/* declare function blocked(): void; */
declare var alpha: number, beta: string;
declare let gamma: boolean;
declare const delta: 1;
declare function epsilon(x: number): { a: number };
declare function zeta<T>(x: T): T;
declare class ClassValue<T = any> extends Base implements Face {
  private method(): void;
}
declare namespace Space {
  interface Nested { x: number }
  const inner: number;
}
declare abstract class AbstractOne {}
declare enum Color { Red, Green }
declare const enum ConstColor { Red }
interface InterfaceOne { a: number }
interface GenericOne<T> extends Base<T> { value: T }
type AliasOne = { a: number };
type AliasTwo<T> = T | null;
type Template = `x${number}`;
declare global {
  interface GlobalOne {}
  var globalValue: number;
}
declare module "pkg" {
  export const inside: number;
}
const sample = "declare var textOnly: number;";
"""

const expected_values = ["AbstractOne", "ClassValue", "Color", "ConstColor", "Space", "alpha", "beta", "delta", "epsilon", "gamma", "sample", "zeta"]
const expected_types = ["AbstractOne", "AliasOne", "AliasTwo", "ClassValue", "Color", "ConstColor", "GenericOne", "InterfaceOne", "Template"]

pure parsed(text: Str, name: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name:, text:))
}

pure sourced(text: Str) -> List[model.Source] {
  [model.Source(id: model.FileId(0), name: "lib.d.ts", text:)]
}

let parsed_fixture = parsed(fixture, "lib.d.ts")
assert parsed_fixture.diagnostics.is_empty()
let declared = environment.from_parsed([parsed_fixture])
let scanned = environment.scan(sourced(fixture))

assert (declared.values.keys() |> sort()) == expected_values, "declared values: " + (declared.values.keys() |> sort()).join(",")
assert (declared.types.keys() |> sort()) == expected_types, "declared types: " + (declared.types.keys() |> sort()).join(",")
assert (scanned.values.keys() |> sort()) == expected_values, "scanned values: " + (scanned.values.keys() |> sort()).join(",")
assert (scanned.types.keys() |> sort()) == expected_types, "scanned types: " + (scanned.types.keys() |> sort()).join(",")

let empty = environment.empty()
assert !environment.value_known(empty, "alpha") and !environment.type_known(empty, "InterfaceOne")

let values_for = environment.from_parsed([parsed("declare var one: number;\n", "a.d.ts")])
let types_for = environment.from_parsed([parsed("interface Two {}\n", "b.d.ts")])
let merged = environment.merge(values_for, types_for)
assert environment.value_known(merged, "one") and environment.type_known(merged, "Two")
assert !environment.type_known(values_for, "Two") and !environment.value_known(types_for, "one")

let scanned_values = environment.scan(sourced("declare var one: number;\n"))
let scanned_types = environment.scan(sourced("interface Two {}\n"))
let scanned_both = environment.merge(scanned_values, scanned_types)
assert environment.value_known(scanned_both, "one") and environment.type_known(scanned_both, "Two")

for text in [
  "\n// declare var one: number;\nexport {};\n",
  "\n/* declare function one(): void; */\nexport {};\n",
  "\ndeclare namespace Outer {\n  declare var nested: number;\n  interface Nested {}\n}\n",
  "declare module \"pkg\" {\n  export const inside: number;\n}\n",
  "export {};\n",
] {
  let found = environment.scan(sourced(text))
  assert found.values.keys().is_empty() or "namespace Outer" in text, text
  assert found.types.keys().is_empty(), text
}
let nested_namespace = environment.scan(sourced("declare namespace Outer {\n  declare var nested: number;\n}\n"))
assert !environment.value_known(nested_namespace, "nested")
assert environment.value_known(nested_namespace, "Outer")

## merge: the union of two environments takes the larger name set and adds the other's names, keeps existing member order with only new members appended, lets the incoming side win for generics and required counts, and fills constraint slots positionally.
let alpha_env = environment.from_lists(["one", "shared"], ["TypeOne"], {Box: ["a", "b"], OnlyA: ["x"]}, {BaseA: ["b1"]}, {Gen: "T"}, {Gen: 1}, {Gen: ["", "U"]})
let beta_env = environment.from_lists(["shared", "two"], ["TypeTwo", "TypeOne"], {Box: ["b", "c", "a"], OnlyB: ["y"]}, {BaseA: ["b1", "b2"]}, {Gen: "T, U", GenB: "V"}, {Gen: 2, GenB: 1}, {Gen: ["X"], GenB: ["", "W"]})
let both = environment.merge(alpha_env, beta_env)
assert (both.values.keys() |> sort()) == ["one", "shared", "two"]
assert (both.types.keys() |> sort()) == ["TypeOne", "TypeTwo"]
assert environment.members_of(both, "Box") == ["a", "b", "c"]
assert environment.members_of(both, "OnlyA") == ["x"] and environment.members_of(both, "OnlyB") == ["y"]
assert (both.type_bases.get("BaseA") ?? []) == ["b1", "b2"]
assert (both.type_generics.get("Gen") ?? "") == "T, U" and (both.type_generics.get("GenB") ?? "") == "V"
assert (both.type_required.get("Gen") ?? 0) == 2 and (both.type_required.get("GenB") ?? 0) == 1
assert (both.type_constraints.get("Gen") ?? []) == ["X", "U"]
assert (both.type_constraints.get("GenB") ?? []) == ["", "W"]
assert (alpha_env.values.keys() |> sort()) == ["one", "shared"] and environment.members_of(alpha_env, "Box") == ["a", "b"], "merge leaves its left operand unchanged"
assert environment.members_of(beta_env, "Box") == ["b", "c", "a"] and (beta_env.type_generics.get("Gen") ?? "") == "T, U", "merge leaves its right operand unchanged"
let reversed = environment.merge(beta_env, alpha_env)
assert (reversed.values.keys() |> sort()) == ["one", "shared", "two"] and (reversed.types.keys() |> sort()) == ["TypeOne", "TypeTwo"]
assert environment.members_of(reversed, "Box") == ["b", "c", "a"], "the existing member list keeps its order and gains only new names"
assert (reversed.type_generics.get("Gen") ?? "") == "T" and (reversed.type_required.get("Gen") ?? 0) == 1, "the incoming side wins for generics and required counts"
assert (reversed.type_constraints.get("Gen") ?? []) == ["X", "U"]
let only_alpha = environment.merge(alpha_env, empty)
assert (only_alpha.values.keys() |> sort()) == ["one", "shared"] and environment.members_of(only_alpha, "Box") == ["a", "b"] and (only_alpha.type_constraints.get("Gen") ?? []) == ["", "U"]
let only_beta = environment.merge(empty, beta_env)
assert (only_beta.values.keys() |> sort()) == ["shared", "two"] and environment.members_of(only_beta, "Box") == ["b", "c", "a"] and (only_beta.type_generics.get("Gen") ?? "") == "T, U"
let many_values = environment.from_lists(["a1", "a2", "a3", "a4", "shared"], ["T1", "T2", "T3"], {}, {}, {}, {}, {})
let few_values = environment.from_lists(["shared", "b1"], ["T1"], {}, {}, {}, {}, {})
assert (environment.merge(many_values, few_values).values.keys() |> sort()) == ["a1", "a2", "a3", "a4", "b1", "shared"]
assert (environment.merge(few_values, many_values).values.keys() |> sort()) == ["a1", "a2", "a3", "a4", "b1", "shared"]
assert (environment.merge(many_values, few_values).types.keys() |> sort()) == ["T1", "T2", "T3"]
assert (environment.merge(few_values, many_values).types.keys() |> sort()) == ["T1", "T2", "T3"]
let scanned_merge = environment.merge(environment.scan(sourced("declare var m1: number;\n")), environment.scan(sourced("interface M2 {}\n")))
assert environment.value_known(scanned_merge, "m1") and environment.type_known(scanned_merge, "M2") and environment.members_of(scanned_merge, "M2") == []

print "environment tests passed"
