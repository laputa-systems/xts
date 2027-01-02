import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const [, , deps, pages, assets, page] = process.argv;
const { Window } = await import(pathToFileURL(join(deps, 'node_modules/happy-dom/lib/index.js')));

const lines = [];
const note = (...parts) => lines.push(parts.join(' '));
const digest = (text) => createHash('sha256').update(text).digest('hex').slice(0, 12);

const window = new Window({ url: 'https://dash.test/' + page, width: 1440, height: 900 });
const document = window.document;
const timers = [];
window.setTimeout = (callback, delay) => {
  timers.push([delay, callback]);
  return timers.length;
};
window.clearTimeout = () => {};
window.requestAnimationFrame = (callback) => window.setTimeout(callback, 16);
const effects = [];
window.Element.prototype.scrollIntoView = function (options) {
  effects.push('scroll ' + (this.id || this.className || this.tagName) + ' ' + JSON.stringify(options));
};
Object.defineProperty(window.HTMLElement.prototype, 'offsetParent', {
  get() {
    for (let node = this; node && node !== document.body; node = node.parentElement) if (node.hidden) return null;
    return document.body;
  },
});
for (const name of ['offsetWidth', 'clientWidth', 'scrollWidth', 'offsetLeft']) {
  Object.defineProperty(window.HTMLElement.prototype, name, { get: () => 100, configurable: true });
}
// happy-dom 14.12.3 has no HTMLTableElement: table parts parse as generic elements and tBodies, rows, cells and cellIndex are undefined, while the dashboard scripts read them.
const childrenNamed = (node, names) => [...node.children].filter((child) => names.includes(child.tagName));
if (!('tBodies' in document.createElement('table'))) Object.defineProperties(window.HTMLElement.prototype, {
  tBodies: {
    get() {
      return this.tagName === 'TABLE' ? childrenNamed(this, ['TBODY']) : undefined;
    },
    configurable: true,
  },
  rows: {
    get() {
      if (this.tagName === 'TABLE') {
        return [...this.children].flatMap((child) => {
          if (child.tagName === 'TR') return [child];
          if (['THEAD', 'TBODY', 'TFOOT'].includes(child.tagName)) return childrenNamed(child, ['TR']);
          return [];
        });
      }
      return ['THEAD', 'TBODY', 'TFOOT'].includes(this.tagName) ? childrenNamed(this, ['TR']) : undefined;
    },
    configurable: true,
  },
  cells: {
    get() {
      return this.tagName === 'TR' ? childrenNamed(this, ['TD', 'TH']) : undefined;
    },
    configurable: true,
  },
  cellIndex: {
    get() {
      if (!['TD', 'TH'].includes(this.tagName) || !this.parentElement) return -1;
      return childrenNamed(this.parentElement, ['TD', 'TH']).indexOf(this);
    },
    configurable: true,
  },
});
const copied = [];
Object.defineProperty(window.navigator, 'clipboard', {
  value: { writeText: (text) => { copied.push(text); return Promise.resolve(); } },
  configurable: true,
});
const rows = (window.depsFake = {});
void rows;

const html = readFileSync(join(pages, page), 'utf8');
const scriptTag = /<script\b[^>]*\bsrc="([^"]+)"[^>]*><\/script>/g;
const scripts = [...html.matchAll(scriptTag)].map((match) => match[1]);
document.write(html.replace(scriptTag, ''));
note('page', page, 'body', document.body.innerHTML.length);

class FakeGraph {
  constructor(options) {
    this.options = options;
    this.nodes = new Map();
    this.edgeMap = new Map();
  }
  addNode(key, attributes) {
    this.nodes.set(key, attributes);
  }
  addEdgeWithKey(key, source, target, attributes) {
    this.edgeMap.set(key, [source, target, attributes]);
  }
  edges() {
    return [...this.edgeMap.keys()];
  }
  source(key) {
    return this.edgeMap.get(key)[0];
  }
  target(key) {
    return this.edgeMap.get(key)[1];
  }
}
const sigmas = [];
class FakeSigma {
  constructor(graph, canvas, options) {
    this.graph = graph;
    this.canvas = canvas;
    this.options = options;
    this.handlers = new Map();
    this.log = [];
    sigmas.push(this);
    note('sigma new nodes', graph.nodes.size, 'edges', graph.edgeMap.size);
  }
  on(event, handler) {
    this.handlers.set(event, handler);
  }
  kill() {
    note('sigma kill');
  }
  refresh() {
    note('sigma refresh');
  }
  setCustomBBox(box) {
    note('sigma bbox', JSON.stringify(box));
  }
  getCamera() {
    return { reset: (options) => { note('camera reset', JSON.stringify(options)); return Promise.resolve(); } };
  }
}
const marker = (name) => () => ({ marker: name });
window.eval('window.__fake = 1');
window.HTMLCanvasElement.prototype.getContext = function (kind) {
  return kind === 'webgl2' ? { fake: true } : null;
};

function state(label) {
  const hash = window.location.hash;
  note(label, 'dom', digest(document.body.innerHTML), document.body.innerHTML.length, 'hash', JSON.stringify(hash), 'effects', effects.length, 'copied', copied.length);
}

function run(file) {
  let text = readFileSync(join(assets, file), 'utf8');
  if (file === 'vendor/atlas.vendor.js') {
    window.AtlasVendor = { Graph: FakeGraph, Sigma: FakeSigma, pathLine: marker('pathLine'), extremityArrow: marker('extremityArrow'), layerPlain: marker('layerPlain') };
    return;
  }
  try {
    window.eval(text);
    note('script', file, 'ran');
  } catch (error) {
    note('script', file, 'threw', error && error.constructor ? error.constructor.name : typeof error);
  }
}

for (const src of scripts) run(src.replace(/^assets\//, ''));
state('loaded');

const fire = (target, type, init = {}) => {
  const Event = type.startsWith('key') ? window.KeyboardEvent : type.startsWith('mouse') || type === 'click' ? window.MouseEvent : window.Event;
  const event = new Event(type, { bubbles: true, cancelable: true, ...init });
  target.dispatchEvent(event);
  return event.defaultPrevented;
};
const flush = () => {
  const due = timers.splice(0);
  for (const [delay, callback] of due) {
    note('timer', delay);
    callback();
  }
};
const step = async (label, action) => {
  try {
    const result = action();
    if (result && typeof result.then === 'function') await result;
    await new Promise((resolve) => setImmediate(resolve));
    flush();
    state(label);
  } catch (error) {
    note(label, 'threw', error && error.constructor ? error.constructor.name : typeof error);
    if (process.env.TRACE_ERRORS) console.error(label, error && error.stack ? error.stack.split('\n').slice(0, 4).join(' | ') : error);
  }
};
const all = (selector) => [...document.querySelectorAll(selector)];

const keys = ['/', 'j', 'j', 'k', 'k', 'Enter', 'x', 'J', 'Escape', 'ArrowDown'];
for (const key of keys) {
  await step('key ' + key, () => note('prevented', fire(document.body, 'keydown', { key })));
}

const input = document.querySelector('#search');
if (input) {
  for (const query of ['', 'serde', 'SERDE', 'a', ' lib ', 'pkg:cargo', 'cargo', 'npm', 'zzzz', 'x']) {
    await step('search ' + JSON.stringify(query), () => {
      input.value = query;
      fire(input, 'input');
      note('results', document.querySelector('#search-results').innerHTML.length, document.querySelector('#search-results').style.display);
    });
    if (typeof window.searchDeps === 'function') { const found = window.searchDeps(query); note('searchDeps', JSON.stringify(query), found.length, digest(JSON.stringify(found))); }
  }
  await step('search focus', () => fire(input, 'focus'));
  await step('key / in input', () => note('prevented', fire(input, 'keydown', { key: '/' })));
  await step('click outside', () => fire(document.body, 'click'));
  for (const link of all('#search-results a').slice(0, 3)) await step('click result', () => fire(link, 'click'));
}

for (const scope of all('[data-table-scope]')) {
  const field = scope.querySelector('[data-table-search]');
  const more = scope.querySelector('[data-more]');
  for (const value of ['', 'a', 'cargo', 'zzzz', ' NPM ']) {
    if (field) await step('table ' + JSON.stringify(value), () => { field.value = value; fire(field, 'input'); });
  }
  if (more) await step('table more', () => fire(more, 'click'));
}

for (const holder of all('[data-tip]').slice(0, 8)) {
  await step('tip over', () => fire(holder, 'mouseover', { clientX: 30, clientY: 40 }));
  await step('tip move', () => fire(holder, 'mousemove', { clientX: 60, clientY: 70 }));
}
await step('tip out', () => fire(document.body, 'mouseover'));
await step('tip move hidden', () => fire(document.body, 'mousemove', { clientX: 5, clientY: 5 }));

for (const button of all('[data-copy]').slice(0, 3)) {
  await step('copy', () => fire(button, 'click'));
  note('copied', JSON.stringify(copied));
}

const hashes = [];
if (page === 'packages.html') {
  for (const section of all('.package').slice(0, 6)) hashes.push('#pkg=' + encodeURIComponent(section.getAttribute('data-purl')));
  hashes.push('#pkg=nothing', '#pkg=%E0%A4%A', '#other', '');
} else if (page === 'world.html') {
  for (const details of all('details[id^="ecosystem-"]').slice(0, 6)) hashes.push('#' + details.id);
  hashes.push('#ecosystem-nothing', '#top', '');
} else if (page === 'weight.html') {
  hashes.push('#lang=npm', '#lang=cargo,pypi', '#lang=zzz', '#platform=linux-x64-musl', '#platform=darwin-arm64&dev=1', '#platform=bad', '#dev=1&lang=go,other', '');
  for (const row of all('[data-weight-row]').slice(0, 4)) hashes.push('#repo=' + (row.getAttribute('data-repo') ?? row.getAttribute('data-label') ?? '').replace(/%2F/g, '/'));
}
for (const hash of hashes) {
  await step('hash ' + hash, () => {
    window.location.hash = hash;
    fire(window, 'hashchange');
  });
}

if (page === 'weight.html') {
  for (const selector of ['[data-lang-toggle]', '[data-platform-toggle]', '[data-dev-toggle]']) {
    for (const toggle of all(selector)) await step('toggle ' + selector + ' ' + (toggle.getAttribute(selector.slice(1, -1)) ?? ''), () => fire(toggle, 'click'));
  }
  for (const toggle of all('[data-lang-toggle]')) await step('toggle again', () => fire(toggle, 'click'));
  const handle = window.depsWeight;
  if (handle) {
    note('handle', Object.keys(handle).join(','));
    for (const value of [0, 1, 999, 1000, 1024, 12345, 1048576, 5e6, 3e9, 7.5e12, -1, NaN]) note('formatBytes', value, JSON.stringify(handle.formatBytes(value)));
    for (const hash of ['', '#', '#lang=npm', '#lang=cargo,zzz&platform=all&dev=1&repo=a%2Fb', '#platform=nope']) {
      const view = handle.parseHash(hash);
      note('parseHash', JSON.stringify(hash), JSON.stringify(view), JSON.stringify(handle.formatHash(view)));
    }
  }
}

if (page === 'lines.html') {
  for (const button of all('[data-closure]').slice(0, 3)) await step('closure ' + (button.getAttribute('data-closure') ?? ''), () => fire(button, 'click'));
  for (const hash of ['#closure=server', '#closure=fleet', '#split=language', '#language=Rust', '#unknown=1', '']) {
    await step('hash ' + JSON.stringify(hash), () => { window.location.hash = hash; fire(window, 'hashchange'); });
  }
}

if (page === 'stack.html') {
  for (const chip of all('.stack-chip[data-repo]').slice(0, 6)) {
    const repo = chip.getAttribute('data-repo') ?? '';
    await step('chip enter ' + repo, () => fire(chip, 'mouseenter'));
    await step('chip click ' + repo, () => fire(chip, 'click'));
  }
  for (const button of all('button[data-tie]').slice(0, 3)) await step('tie ' + (button.getAttribute('data-tie') ?? ''), () => fire(button, 'click'));
  await step('stack escape', () => fire(document.body, 'keydown', { key: 'Escape' }));
  for (const hash of ['#repo=joshuarli/ctrs', '#repo=laputa-systems/xsh', '#repo=bad', '']) {
    await step('hash ' + JSON.stringify(hash), () => { window.location.hash = hash; fire(window, 'hashchange'); });
  }
}

if (page === 'explore.html') {
  const sigma = sigmas[sigmas.length - 1];
  const probeReducers = (label) => {
    const live = sigmas[sigmas.length - 1];
    if (!live) return;
    const nodes = [...live.graph.nodes.entries()];
    const edges = [...live.graph.edgeMap.entries()];
    let nodeDigest = '';
    let edgeDigest = '';
    for (const [key, attributes] of nodes) nodeDigest += JSON.stringify(live.options.nodeReducer(key, { ...attributes }, attributes));
    for (const [key, [, , attributes]] of edges) edgeDigest += JSON.stringify(live.options.edgeReducer(key, { ...attributes }, attributes, {}, {}, live.graph));
    note('reducers', label, nodes.length, edges.length, digest(nodeDigest), digest(edgeDigest));
  };
  if (sigma) {
    probeReducers('initial');
    const keysList = [...sigma.graph.nodes.keys()];
    note('nodes', digest(JSON.stringify([...sigma.graph.nodes.entries()])), 'edges', digest(JSON.stringify([...sigma.graph.edgeMap.entries()])));
    const press = async (label, action) => {
      await step(label, action);
      probeReducers(label);
    };
    for (const query of ['', 'serde', 'cargo', 'a', 'zzzz']) {
      const field = document.getElementById('atlas-search');
      if (field) await press('atlas search ' + JSON.stringify(query), () => { field.value = query; fire(field, 'input'); });
    }
    for (const result of all('#atlas-search-results button, #atlas-search-results a, #atlas-search-results [role=option], #atlas-search-results li').slice(0, 3)) await press('atlas result', () => fire(result, 'click'));
    const select = document.getElementById('atlas-ecosystem');
    if (select) for (const option of [...select.options].slice(0, 5)) await press('atlas ecosystem ' + option.value, () => { select.value = option.value; fire(select, 'change'); });
    for (const id of ['atlas-relation', 'atlas-fit', 'atlas-reset', 'atlas-fleet', 'atlas-relation']) {
      const button = document.getElementById(id);
      if (button) await press('atlas ' + id, () => fire(button, 'click'));
    }
    const live = () => sigmas[sigmas.length - 1];
    for (const key of keysList.slice(0, 12)) {
      await press('atlas enter ' + key, () => live().handlers.get('enterNode')({ node: key }));
      await press('atlas leave', () => live().handlers.get('leaveNode')({}));
      await press('atlas click ' + key, () => live().handlers.get('clickNode')({ node: key }));
    }
    await press('atlas focus', () => live().handlers.get('clickNode')({ node: 'repo:joshuarli/ctrs' }));
    for (const key of [...live().graph.nodes.keys()].slice(0, 14)) {
      await press('atlas inner enter ' + key, () => live().handlers.get('enterNode')({ node: key }));
      await press('atlas inner click ' + key, () => live().handlers.get('clickNode')({ node: key }));
    }
    for (const button of all('#atlas-inspector button, #atlas-inspector a').slice(0, 6)) await press('atlas inspector', () => fire(button, 'click'));
    await press('atlas stage', () => live().handlers.get('clickStage')({}));
    await press('atlas escape', () => fire(document.body, 'keydown', { key: 'Escape' }));
    await press('atlas escape again', () => fire(document.body, 'keydown', { key: 'Escape' }));
    await press('atlas lost', () => live().handlers.get('webglContextLost')({}));
    await press('atlas restored', () => live().handlers.get('webglContextRestored')({}));
  } else {
    note('atlas has no sigma', document.getElementById('atlas-fallback') ? document.getElementById('atlas-fallback').dataset.reason : '');
  }
}

for (const line of effects) note('effect', line);
console.log(lines.join('\n'));
console.log('lines ' + lines.length);
window.close();
