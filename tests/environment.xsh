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

print "environment tests passed"
