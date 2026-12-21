import * as lf from './lf.EXT';
import * as crlf from './crlf.EXT';
for (const [name, mod] of [['lf', lf], ['crlf', crlf]]) {
  console.log(name, JSON.stringify([mod.banner('n'), mod.shout('w'), mod.pair(3), mod.separator().charCodeAt(1), mod.after()]));
}
