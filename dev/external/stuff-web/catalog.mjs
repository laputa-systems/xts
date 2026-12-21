import { readFileSync } from 'node:fs';

const [, , path] = process.argv;
const source = readFileSync(path, 'utf8');
const words = ['serde', 'json', 'tokio', 'react', 'dom', 'numpy', 'requests', 'alpine', 'busybox', 'musl', 'cafe', 'resume', 'naive', 'rustls', 'hyper', 'axum', 'flask', 'django', 'lodash', 'express'];
const registries = ['cargo', 'npm', 'pypi', 'oci'];
const sources = ['crates.io', 'registry.npmjs.org', 'pypi.org', 'docker.io', 'github.com'];
const accented = ['Caf\u00e9', 'r\u00e9sum\u00e9', 'na\u00efve', 'Z\u00fcrich'];
const names = [];
for (let index = 0; index < 90; index++) names.push(index < accented.length ? accented[index] + '-' + index : words[index % words.length] + '-' + words[(index * 7 + 3) % words.length] + '-' + index);

names[20] = 'serde-json';
names[21] = 'json-serde-derive';
names[22] = 'serde_json-core';
names[23] = 'Serde JSON Pointer';
names[25] = 'npm-helper';
names[26] = 'oci-tools';

function scenario(label, options) {
  const lines = [];
  const note = (...parts) => lines.push(parts.join(' '));
  const listeners = { document: {} };
  const element = (name) => ({
    name,
    hidden: false,
    open: false,
    value: '',
    textContent: '',
    dataset: {},
    children: [],
    classes: [],
    listeners: {},
    classList: { add: (value) => { element.last = name; note('class', name, value); } },
    addEventListener(type, callback) { note('listen', name, type); (this.listeners[type] ??= []).push(callback); },
    focus() { note('focus', name); },
    closest(selector) { note('closest', selector); return options.insideInput ? this : null; },
    append(...nodes) {
      note('append', name, nodes.length, nodes.slice(0, 5).map((node) => node.dataset.name).join(','));
      for (const node of nodes) {
        const at = this.children.indexOf(node);
        if (at >= 0) this.children.splice(at, 1);
      }
      this.children.push(...nodes);
    },
  });
  const box = element('box');
  box.hidden = true;
  const input = element('input');
  const list = element('list');
  const browse = element('browse');
  const empty = element('empty');
  const more = element('more');
  list.children = names.map((name, index) => {
    const row = element('row' + index);
    row.hidden = false;
    row.dataset = { name, registry: registries[index % registries.length], source: sources[index % sources.length] };
    return row;
  });
  const parts = { '[data-package-search-box]': box, '[data-package-search]': input, '[data-packages]': list, '[data-browse]': browse, '[data-no-match]': empty, '[data-more]': more };
  let hash = options.hash ?? '';
  const location = { get hash() { return hash; }, set hash(value) { note('hash', value); hash = value; } };
  const document = {
    querySelector(selector) { note('query', selector); return options.missing === selector ? null : parts[selector] ?? null; },
    addEventListener(type, callback) { note('listen', 'document', type); (listeners.document[type] ??= []).push(callback); },
  };
  const dispatch = (callbacks, event) => {
    for (const callback of callbacks ?? []) {
      try { callback(event); } catch (error) { note('callback threw', error && error.constructor ? error.constructor.name : typeof error); }
    }
  };
  const snapshot = (step) => {
    const shown = list.children.filter((row) => !row.hidden).map((row) => row.dataset.name);
    note('state', step, 'shown', shown.length, shown.slice(0, 20).join('|'), 'empty', empty.hidden, 'more', more.hidden, JSON.stringify(more.textContent), 'box', box.hidden, 'open', browse.open, 'hash', hash, 'order', list.children.slice(0, 3).map((row) => row.dataset.name).join('|'));
  };
  note('scenario', label);
  const run = new Function('document', 'location', source);
  try {
    run(document, location);
    note('loaded');
  } catch (error) {
    note('load threw', error && error.constructor ? error.constructor.name : typeof error);
  }
  snapshot('load');
  for (const query of ['', '   ', 'serde', 'serd', 'sede', 'serde json', 'JSON  serde', 'cafe', 'CAF\u00c9', 'resume', 'naive', 'zurich', 'xyzzy', 'pypi', 'docker.io', 'tokio-', 'e', 'busybox', 'musl alp', '1', 'npm', 'oci', 'cargo']) {
    input.value = query;
    dispatch(input.listeners.input, { target: input });
    snapshot('input ' + JSON.stringify(query));
    if (query === 'pypi') {
      dispatch(more.listeners.click, { target: more });
      snapshot('click more');
      input.value = 'serde';
      dispatch(input.listeners.input, { target: input });
      snapshot('input again');
    }
  }
  for (const [key, flags, hashBefore] of [['/', {}, ''], ['/', {}, '#top'], ['/', {}, '#find'], ['/', { metaKey: true }, ''], ['/', { ctrlKey: true }, ''], ['/', { altKey: true }, ''], ['a', {}, '']]) {
    hash = hashBefore;
    note('key', key, JSON.stringify(flags), JSON.stringify(hashBefore));
    dispatch(listeners.document.keydown, { key, metaKey: false, ctrlKey: false, altKey: false, ...flags, target: input, preventDefault() { note('preventDefault'); } });
  }
  return lines;
}

const out = [];
out.push(...scenario('full', {}));
out.push(...scenario('inside-input', { insideInput: true }));
out.push(...scenario('hash-find', { hash: '#find' }));
out.push(...scenario('no-more', { missing: '[data-more]' }));
console.log(out.join('\n'));
console.log('lines ' + out.length);
