import config from "./config.json" with { type: "json" };
import * as names from "./names.json" with { "type": 'json', };

declare global {
  var __seed: number;
  interface Array<T> {
    total(): number;
  }
  function shout(text: string): string;
  type Seed = number;
}

declare let counter: number;
declare var label: string;
declare const marker: Map<string, number[]>;
export declare const phantom: number;
export declare var shadow: string[];

Object.defineProperty(globalThis, "__seed", { value: 7 });
Object.defineProperty(globalThis, "counter", { value: 3 });
Object.defineProperty(globalThis, "label", { value: "tag" });
Object.defineProperty(globalThis, "shout", { value: (text: string) => text + "!" });

export const results = {
  seed: __seed,
  counter,
  label,
  shouted: shout(config.name),
  items: config.items.length,
  first: names.default[0],
};
