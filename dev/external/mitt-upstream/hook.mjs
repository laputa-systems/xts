import { registerHooks } from 'node:module';
import { readFileSync } from 'node:fs';
import { dirname, resolve as join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const manifest = (directory) => JSON.parse(readFileSync(join(directory, 'package.json'), 'utf8'));
const bare = /^(?:@[a-z0-9-]+\/)?[a-z0-9][a-z0-9._-]*$/;

registerHooks({
  resolve(specifier, context, next) {
    if (!context.parentURL || !context.conditions.includes('import')) return next(specifier, context);
    const parent = fileURLToPath(context.parentURL);
    if (specifier === '..') {
      const root = join(dirname(parent), '..');
      const exported = manifest(root).exports;
      const target = exported.import ?? exported.default;
      return next(pathToFileURL(join(root, target)).href, context);
    }
    if (bare.test(specifier)) {
      for (let directory = dirname(parent); ; directory = dirname(directory)) {
        const meta = join(directory, 'node_modules', specifier, 'package.json');
        try {
          const found = JSON.parse(readFileSync(meta, 'utf8'));
          if (found.exports === undefined && typeof found.module === 'string') {
            return next(pathToFileURL(join(dirname(meta), found.module)).href, context);
          }
          break;
        } catch {}
        if (dirname(directory) === directory) break;
      }
    }
    return next(specifier, context);
  },
});
