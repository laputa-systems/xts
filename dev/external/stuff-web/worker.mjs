import { copyFileSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { basename, dirname, join } from 'node:path';
import { pathToFileURL } from 'node:url';

const [, , bundle, stuff, kind] = process.argv;
const worker = join(stuff, 'crates/stuff-worker');
const stage = join(dirname(bundle), 'stage-' + basename(bundle));
rmSync(stage, { recursive: true, force: true });
mkdirSync(join(stage, 'build/wasm'), { recursive: true });
mkdirSync(join(stage, 'vendor/stats-producer'), { recursive: true });
for (const name of ['stuff_worker.js', 'stuff_worker_bg.wasm']) copyFileSync(join(worker, 'build/wasm', name), join(stage, 'build/wasm', name));
writeFileSync(join(stage, 'build/wasm/stuff_worker_bg.wasm.mjs'), "import { readFileSync } from 'node:fs';\nexport default new WebAssembly.Module(readFileSync(new URL('./stuff_worker_bg.wasm', import.meta.url)));\n");
for (const name of readdirSync(join(worker, 'vendor/stats-producer'))) if (name.endsWith('.js')) copyFileSync(join(worker, 'vendor/stats-producer', name), join(stage, 'vendor/stats-producer', name));
let text = readFileSync(bundle, 'utf8').replace(/(["'])\.\.\/(build|vendor)\//g, '$1./$2/');
const specifier = /(["'])\.\/build\/wasm\/stuff_worker_bg\.wasm\1/g;
if ((text.match(specifier) ?? []).length !== 1) throw new Error('the bundle does not import the wasm module once');
text = text.replace(specifier, (_, quote) => quote + './build/wasm/stuff_worker_bg.wasm.mjs' + quote);
writeFileSync(join(stage, 'bundle.mjs'), text);

const lines = [];
const calls = [];
const fetched = [];
const pending = [];
const bucket = (name) => {
  const store = new Map();
  const sum = (bytes) => '"' + createHash('md5').update(bytes).digest('hex') + '"';
  const made = (key, bytes, slice) => ({
    key,
    size: bytes.length,
    etag: sum(bytes).slice(1, -1),
    httpEtag: sum(bytes),
    body: slice === null ? null : new ReadableStream({ start(controller) { controller.enqueue(slice); controller.close(); } }),
    text: async () => Buffer.from(bytes).toString('utf8'),
    arrayBuffer: async () => bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.length),
  });
  const bytesOf = (value) => (typeof value === 'string' ? new TextEncoder().encode(value) : new Uint8Array(value));
  return {
    async get(key, options) {
      calls.push(name + ' get ' + key + ' ' + JSON.stringify(options ?? null));
      const bytes = store.get(key);
      if (!bytes) return null;
      const range = options && options.range;
      return made(key, bytes, range ? bytes.subarray(range.offset, range.offset + range.length) : bytes);
    },
    async head(key) {
      calls.push(name + ' head ' + key);
      const bytes = store.get(key);
      return bytes ? made(key, bytes, null) : null;
    },
    async put(key, value) {
      calls.push(name + ' put ' + key);
      store.set(key, bytesOf(value));
      return made(key, store.get(key), null);
    },
    async delete(key) {
      calls.push(name + ' delete ' + key);
      store.delete(key);
    },
    async list(options) {
      calls.push(name + ' list ' + JSON.stringify(options ?? null));
      const prefix = (options && options.prefix) ?? '';
      return { objects: [...store.keys()].filter((key) => key.startsWith(prefix)).sort().map((key) => ({ key })), truncated: false };
    },
  };
};

const routes = JSON.stringify([
  { host: 'crates.test', bucket_binding: 'MYCRATES', key_prefix: '' },
  { host: 'crates-blobs.test', bucket_binding: 'MYCRATES', key_prefix: '' },
  { host: 'npm.test', bucket_binding: 'MYNPM', key_prefix: '' },
  { host: 'pypi.test', bucket_binding: 'PYPI', key_prefix: '' },
  { host: 'oci.test', bucket_binding: 'OCI', key_prefix: '' },
  { host: 'mirror.test', bucket_binding: 'MIRROR', key_prefix: '' },
]);
const env = { STUFF_RELEASE: 'test', STUFF_ROUTES: routes, STUFF_UNIFIED_HOST: 'stuff.test', STUFF_OCI_HOST: 'oci.test', STUFF_CARGO_BLOB_HOST: 'crates-blobs.test', STUFF_OCI_BLOB_HOST: 'oci-blobs.test' };
for (const name of ['MYCRATES', 'MYNPM', 'PYPI', 'OCI', 'OCI_BLOBS', 'MIRROR']) env[name] = bucket(name);
const fixtures = await import(pathToFileURL(join(worker, 'test/fixtures.mjs')));
const server = { getWorker: () => ({ getEnv: async () => env }) };
await fixtures.seed(server);
await fixtures.seedOci(server);
await env.MYCRATES.put('blobs/crate-1.0.0.crate', 'crate-bytes');
await env.MYCRATES.put('generations/g1/registry/config.json', '{"dl":"https://crates-blobs.test/blobs/{crate}-{version}.crate"}');
await env.MIRROR.put('generations/g1/tool-1.0.tar.xz', 'tool-bytes');
calls.length = 0;

const context = { waitUntil: (promise) => { pending.push(promise); }, passThroughOnException() {} };
let origin = async (request) => { fetched.push(request.method + ' ' + request.url); return new Response('{}', { status: 200 }); };
if (kind === 'failover') origin = async (request) => { fetched.push('origin ' + request.method + ' ' + request.url); throw new TypeError('network'); };
globalThis.fetch = (input, init) => origin(input instanceof Request ? input : new Request(input, init));

const loaded = await import(pathToFileURL(join(stage, 'bundle.mjs')));
lines.push('exports ' + Object.keys(loaded).sort().join(','));
lines.push('default ' + typeof loaded.default + ' ' + typeof (loaded.default && loaded.default.fetch));
if (loaded.PublicationCoordinator) lines.push('coordinator ' + typeof loaded.PublicationCoordinator + ' ' + loaded.PublicationCoordinator.name + ' ' + Object.getOwnPropertyNames(loaded.PublicationCoordinator.prototype).sort().join(','));
const handler = loaded.default;

const digest = (bytes) => createHash('sha256').update(bytes).digest('hex').slice(0, 16);
const ignored = new Set(['date']);
async function exchange(label, url, init = {}, vars = {}) {
  const request = new Request(url, init);
  let outcome;
  let seen = {};
  try {
    const response = await handler.fetch(request, { ...env, ...vars }, context);
    const headers = [...response.headers].filter(([key]) => !ignored.has(key)).sort((a, b) => (a[0] < b[0] ? -1 : 1));
    const body = Buffer.from(await response.arrayBuffer());
    outcome = [response.status, JSON.stringify(headers), body.length, digest(body), body.length <= 160 ? JSON.stringify(body.toString('utf8')) : ''].join(' ');
    seen = { status: response.status, etag: response.headers.get('etag') };
  } catch (error) {
    outcome = 'threw ' + (error && error.constructor ? error.constructor.name : typeof error) + ' ' + (error && error.message);
  }
  await Promise.allSettled(pending.splice(0));
  lines.push(label + ' => ' + outcome);
  for (const call of calls.splice(0)) lines.push('    r2 ' + call);
  for (const call of fetched.splice(0)) lines.push('    fetch ' + call);
  return seen;
}

const hex = (digestText) => digestText.slice('sha256:'.length);
const requests = [
  ['GET https://stuff.test/'],
  ['GET https://stuff.test/llms.txt'],
  ['HEAD https://stuff.test/'],
  ['GET https://crates.test/'],
  ['GET https://crates.test/catalog.json'],
  ['GET https://crates.test/llms.txt'],
  ['GET https://crates.test/current/catalog.json'],
  ['GET https://crates.test/current/registry/config.json'],
  ['GET https://crates.test/blobs/crate-1.0.0.crate'],
  ['GET https://crates-blobs.test/blobs/crate-1.0.0.crate'],
  ['GET https://crates.test/nope'],
  ['POST https://crates.test/'],
  ['GET https://crates.test/%2e%2e/x'],
  ['GET https://other.test/'],
  ['GET https://pypi.test/current/simple/wheelpkg/'],
  ['GET https://pypi.test/generations/g1/simple/wheelpkg/index.html'],
  ['GET https://pypi.test/generations/g2/wheels/wheelpkg-1.0-py3-none-any.whl'],
  ['GET https://pypi.test/wheels/wheelpkg-1.0-py3-none-any.whl'],
  ['GET https://pypi.test/wheels/wheelpkg-1.0-py3-none-any.whl', { range: 'bytes=0-3' }],
  ['GET https://pypi.test/wheels/wheelpkg-1.0-py3-none-any.whl', { range: 'bytes=2-' }],
  ['GET https://pypi.test/wheels/wheelpkg-1.0-py3-none-any.whl', { range: 'bytes=-4' }],
  ['GET https://pypi.test/wheels/wheelpkg-1.0-py3-none-any.whl', { range: 'bytes=99-' }],
  ['GET https://pypi.test/wheels/wheelpkg-1.0-py3-none-any.whl', { range: 'bytes=3-1' }],
  ['HEAD https://pypi.test/wheels/wheelpkg-1.0-py3-none-any.whl'],
  ['GET https://pypi.test/wheels/absent-1.0-py3-none-any.whl'],
  ['GET https://pypi.test/nope'],
  ['GET https://npm.test/catalog.json'],
  ['GET https://npm.test/generations/g1/-/tarballs/abc.tgz'],
  ['GET https://npm.test/current/package'],
  ['GET https://npm.test/package/-/abc.tgz'],
  ['GET https://mirror.test/llms.txt'],
  ['GET https://mirror.test/current/tool-1.0.tar.xz'],
  ['GET https://oci.test/v2/'],
  ['GET https://oci.test/llms.txt'],
  ['GET https://oci.test/current/catalog.json'],
  ['GET https://oci.test/v2/example/app/tags/list'],
  ['GET https://oci.test/v2/example/app/tags/list?n=1'],
  ['GET https://oci.test/v2/example/app/tags/list?n=1&last=beta'],
  ['GET https://oci.test/v2/example/app/tags/list?n=%C3%BC'],
  ['GET https://oci.test/v2/other/repo/tags/list'],
  ['GET https://oci.test/v2/example/app/manifests/stable'],
  ['HEAD https://oci.test/v2/example/app/manifests/stable'],
  ['GET https://oci.test/v2/example/app/manifests/' + fixtures.OCI_INDEX],
  ['GET https://oci.test/v2/example/app/manifests/missing'],
  ['GET https://oci.test/v2/Example/app/manifests/stable'],
  ['GET https://oci.test/v2/example/app/blobs/' + fixtures.OCI_LAYER],
  ['GET https://oci.test/v2/example/app/blobs/sha256:00'],
  ['GET https://oci.test/v2/example/app/blobs/sha256:' + '1'.repeat(64)],
  ['GET https://oci.test/v2/example/app/referrers/' + fixtures.OCI_ARM64],
  ['GET https://oci.test/v2/example/app/referrers/' + fixtures.OCI_ARM64 + '?artifactType=' + encodeURIComponent(fixtures.OCI_REFERRER_TYPE)],
  ['GET https://oci-blobs.test/sha256/' + hex(fixtures.OCI_LAYER)],
  ['POST https://oci.test/v2/example/app/blobs/uploads/'],
  ['PUT https://oci.test/v2/example/app/manifests/pushed', { body: '{}' }],
  ['DELETE https://oci.test/v2/example/app/manifests/stable'],
];
for (const [line, headers = {}] of requests) {
  const [method, url] = line.split(' ');
  await exchange(line, url, { method, headers, body: method === 'PUT' ? '{}' : undefined });
}
const tag = await exchange('GET https://crates.test/catalog.json (tag)', 'https://crates.test/catalog.json');
await exchange('GET https://crates.test/catalog.json if-none-match', 'https://crates.test/catalog.json', { headers: { 'if-none-match': tag.etag ?? '' } });
await exchange('GET https://crates.test/catalog.json if-none-match other', 'https://crates.test/catalog.json', { headers: { 'if-none-match': '"other"' } });
await exchange('GET https://crates.test/catalog.json if-match other', 'https://crates.test/catalog.json', { headers: { 'if-match': '"other"' } });

const secured = { STUFF_OCI_PUSH_TOKEN: 'token', STUFF_OCI_PUSH_SECRET: 'secret', STUFF_OCI_WRITER_ORIGIN: 'https://writer.test', STUFF_COORDINATOR_ENABLED: 'true' };
await exchange('POST uploads without a token (secured)', 'https://oci.test/v2/example/app/blobs/uploads/', { method: 'POST' }, secured);
await exchange('POST uploads with a wrong token (secured)', 'https://oci.test/v2/example/app/blobs/uploads/', { method: 'POST', headers: { authorization: 'Bearer wrong' } }, secured);
await exchange('POST uploads with the token (secured)', 'https://oci.test/v2/example/app/blobs/uploads/', { method: 'POST', headers: { authorization: 'Bearer token' } }, secured);
await exchange('GET catalog with the coordinator enabled', 'https://crates.test/catalog.json', {}, secured);

const events = { APPLICATION_EVENTS_ENDPOINT: 'https://events.test/ingest', APPLICATION_EVENTS_SERVICE: 'stuff', APPLICATION_EVENTS_TOKEN: 'events' };
await exchange('GET catalog with events', 'https://crates.test/catalog.json', {}, events);
await exchange('GET miss with events', 'https://crates.test/nope', {}, events);
await exchange('GET unknown host with events', 'https://other.test/', {}, events);

if (kind === 'failover') {
  const origins = {
    healthy: async (request) => { fetched.push('origin ' + request.method + ' ' + request.url); return new Response('from origin', { status: 200, headers: { 'x-origin': 'yes' } }); },
    missing: async (request) => { fetched.push('origin ' + request.method + ' ' + request.url); return new Response('origin 404', { status: 404 }); },
    broken: async (request) => { fetched.push('origin ' + request.method + ' ' + request.url); return new Response('origin 502', { status: 502 }); },
    unreachable: async (request) => { fetched.push('origin ' + request.method + ' ' + request.url); throw new TypeError('network'); },
  };
  for (const [name, serve] of Object.entries(origins)) {
    origin = serve;
    for (const [method, url] of [['GET', 'https://crates.test/catalog.json'], ['GET', 'https://crates.test/nope'], ['HEAD', 'https://pypi.test/wheels/wheelpkg-1.0-py3-none-any.whl'], ['POST', 'https://oci.test/v2/example/app/blobs/uploads/'], ['PUT', 'https://crates.test/api/v1/crates/new']]) {
      await exchange('origin ' + name + ' ' + method + ' ' + url, url, { method });
    }
  }
}
process.stdout.write(lines.join('\n') + '\nlines ' + lines.length + '\n', () => process.exit(0));
