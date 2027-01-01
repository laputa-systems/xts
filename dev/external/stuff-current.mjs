// Offline differential for the pinned Stuff sources; see stuff-current.md for limits.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { cpSync, existsSync, mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';

const [xshArg, tsrsArg, bunArg, depsArg, wasmArg] = process.argv.slice(2);
if (!wasmArg) throw new Error('usage: node dev/external/stuff-current.mjs XSH TSRS BUN DEPS WASM');
const [xsh, tsrs, bun, deps, wasm] = [xshArg, tsrsArg, bunArg, depsArg, wasmArg].map(value => resolve(value));
const root = process.cwd();
const digest = file => createHash('sha256').update(readFileSync(file)).digest('hex');
const pins = [
  [xsh, 'e5aba37fe0a5d0673f47422f4be63c1d586c615d1b9896cdec93ffca3526fc69'],
  [tsrs, '7773130f65bf439f3098544d5195a065ce191b8423f6c041051768d29a54e51e'],
  [bun, 'f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916'],
  [join(deps, 'node_modules/acorn/dist/acorn.mjs'), '953573b8fdab71599749ea5f2b33d3e760c2116178f9423ee7458dbe39d59453'],
  [wasm, 'd0cf05486cd9fdf57e9f5fd398ae3c1d2709a46fb8a8043a272a0498b59b660a'],
];
for (const [file, expected] of pins) if (digest(file) !== expected) throw new Error(`unexpected digest: ${file}`);
const scratch = join(root, '.work/tmp');
mkdirSync(scratch, { recursive: true });
const work = mkdtempSync(join(scratch, 'stuff-current-'));
const env = { ...process.env, TMPDIR: scratch, PATH: `${join(root, '.work/tools')}:${process.env.PATH}` };
function command(program, args, options = {}) {
  const result = spawnSync(program, args, { cwd: root, env, encoding: 'utf8', maxBuffer: 16 * 1024 * 1024, ...options });
  if (result.error) throw result.error;
  return result;
}
function ok(program, args, options) {
  const result = command(program, args, options);
  if (result.status !== 0) throw new Error(`${program} ${args.join(' ')}: exit ${result.status}\n${result.stdout}\n${result.stderr}`);
  return result.stdout;
}
function requireThat(condition, message) { if (!condition) throw new Error(message); }
const files = ['entry.ts', 'src/coordinator.ts', 'src/gateway.ts', 'src/runtime-types.ts', 'src/s3.ts', 'src/sigv4.ts', 'src/telemetry.ts'];
try {
  const snapshot = join(root, 'tests/external/stuff-current');
  const staged = join(work, 'stuff');
  cpSync(snapshot, staged, { recursive: true });
  const worker = join(staged, 'crates/stuff-worker');
  const web = join(staged, 'crates/stuff-catalog/web');
  const generated = join(worker, 'build/wasm');
  mkdirSync(generated, { recursive: true });
  for (const name of ['stuff_worker.js', 'stuff_worker.d.ts', 'stuff_worker_bg.wasm.d.ts']) {
    cpSync(join(root, 'tests/external/stuff/build/wasm', name), join(generated, name));
  }
  cpSync(wasm, join(generated, 'stuff_worker_bg.wasm'));
  const xtsOut = join(work, 'xts');
  const oracleOut = join(work, 'tsrs');
  ok(xsh, ['src/xts.xsh', '--', 'transpile', '--rewriteRelativeImportExtensions', worker, xtsOut, ...files]);
  ok(tsrs, ['-p', 'tsconfig.json', '--fast', '--outDir', oracleOut], { cwd: worker });
  for (const name of files) {
    const js = name.replace(/\.ts$/, '.js');
    ok(process.execPath, ['dev/external/tokens.mjs', deps, join(xtsOut, js), join(oracleOut, js)]);
  }
  const target = join(xtsOut, 'src/coordinator.js');
  const original = readFileSync(target, 'utf8');
  const changed = original.replace('row.pending = 0', 'row.pending = 1');
  requireThat(changed !== original, 'token mutation did not apply');
  const mutant = join(work, 'mutant.js');
  writeFileSync(mutant, changed);
  const control = command(process.execPath, ['dev/external/tokens.mjs', deps, mutant, join(oracleOut, 'src/coordinator.js')]);
  requireThat(control.status === 1 && control.stdout.startsWith('differ at token'), 'token mutation not detected');
  console.log('Worker: seven tsrs token streams match; token mutation detected');

  const traces = [];
  for (const [name, dir] of [['xts', xtsOut], ['tsrs', oracleOut]]) {
    cpSync(join(worker, 'vendor'), join(dir, 'vendor'), { recursive: true });
    cpSync(generated, join(dir, 'build/wasm'), { recursive: true });
    const bundle = join(work, `${name}.mjs`);
    ok(bun, ['build', join(dir, 'entry.js'), '--format=esm', '--target=browser', '--external', './build/wasm/*', `--outfile=${bundle}`]);
    traces.push(ok(process.execPath, ['dev/external/stuff-web/worker.mjs', bundle, staged, 'entry']));
  }
  requireThat(traces[0] === traces[1] && traces[0].includes('lines 178\n'), 'Worker traces differ or are incomplete');
  for (const status of [' => 206 ', ' => 304 ', ' => 416 ', ' => 404 ']) requireThat(traces[0].includes(status), `missing ${status}`);
  console.log('Worker: 178 trace lines match, including 206/304/416/404 (unqualified older WASM)');

  const xtsCatalog = join(work, 'catalog-xts.js');
  const bunCatalog = join(work, 'catalog-bun.js');
  ok(xsh, ['src/xts.xsh', '--', 'bundle-library', '--iife', web, 'entry.ts', xtsCatalog]);
  ok(bun, ['build', join(web, 'entry.ts'), '--format=iife', '--target=browser', `--outfile=${bunCatalog}`]);
  const catalog = file => ok(process.execPath, ['dev/external/stuff-web/catalog.mjs', file]);
  const left = catalog(xtsCatalog);
  requireThat(left === catalog(bunCatalog) && left.includes('lines 268\n'), 'catalog traces differ or are incomplete');
  const catalogText = readFileSync(xtsCatalog, 'utf8');
  const catalogChanged = catalogText.replace('prefix: true', 'prefix: false');
  requireThat(catalogText !== catalogChanged, 'catalog mutation did not apply');
  writeFileSync(mutant, catalogChanged);
  requireThat(catalog(mutant) !== left, 'catalog mutation not detected');
  console.log('Catalog: 268 page-state lines match Bun; prefix mutation detected');

  const bad = join(work, 'bad');
  mkdirSync(bad);
  writeFileSync(join(bad, 'bad.ts'), 'export const value = ;\n');
  const badXts = join(work, 'bad-xts');
  const badTsrs = join(work, 'bad-tsrs');
  const x = command(xsh, ['src/xts.xsh', '--', 'transpile', bad, badXts, 'bad.ts']);
  const t = command(tsrs, ['--target', 'es2022', '--module', 'esnext', '--noEmitOnError', '--outDir', badTsrs, join(bad, 'bad.ts')]);
  requireThat(x.status === 1 && t.status === 1 && x.stdout.includes('TS1109') && t.stdout.includes('TS1109') && !existsSync(join(badXts, 'bad.js')) && !existsSync(join(badTsrs, 'bad.js')), 'syntax error control failed');
  console.log('Errors: both compilers reject TS1109 without emitting bad.js');
  console.log('Partial evidence only: older generated WASM and declarations are not qualified against this Stuff revision.');
} finally {
  rmSync(work, { recursive: true, force: true });
}
