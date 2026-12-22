import http from 'node:http';
import { createHash } from 'node:crypto';
import { readFileSync, existsSync, mkdtempSync } from 'node:fs';
import { spawn } from 'node:child_process';
const [, , web, bundles, chrome] = process.argv;
if (!chrome) {
  console.error('usage: node smoke.mjs VOXL_WEB_DIR BUNDLE_DIR CHROME');
  process.exit(2);
}
const wait = ms => new Promise(r => setTimeout(r, ms));
const requests = [], text = [], binary = {}; let sockets = [], opened = 0;
const types = { js: 'text/javascript', html: 'text/html', ico: 'image/x-icon', woff2: 'font/woff2' };
const server = http.createServer((q, s) => {
  const p = new URL(q.url, 'http://x').pathname; requests.push(q.method + ' ' + p);
  if (p === '/files/list') { s.setHeader('content-type', 'application/json'); return s.end(JSON.stringify({ path: '', entries: [{ name: 'a.txt', dir: false, size: 3, mtime: 0 }] })); }
  const name = p === '/' ? 'index.html' : p.slice(1);
  const f = [bundles + '/' + name, web + '/' + name].find(existsSync);
  if (!f) { s.statusCode = 404; return s.end(); }
  s.setHeader('content-type', types[name.split('.').pop()] ?? 'text/plain');
  s.end(name === 'index.html' ? readFileSync(f, 'utf8').replaceAll('{{title}}', 'smoke') : readFileSync(f));
});
const frame = t => { const b = Buffer.from(t); const h = b.length < 126 ? Buffer.from([0x81, b.length]) : Buffer.from([0x81, 126, b.length >> 8, b.length & 255]); return Buffer.concat([h, b]); };
server.on('upgrade', (q, sock) => {
  opened++; sockets.push(sock); sock.on('error', () => {});
  sock.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ' + createHash('sha1').update(q.headers['sec-websocket-key'] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').digest('base64') + '\r\n\r\n');
  sock.write(frame(JSON.stringify({ t: 'hello', w: 1280, h: 720, os: 'linux', audio: true, mic: true, stripes: [[0, 360], [360, 360]], files: { upload: true, download: true, dir: '' } })));
  sock.write(frame(JSON.stringify({ t: 'ping', s: 4242 })));
  sock.write(frame(JSON.stringify({ t: 'clip', d: 'from-server' })));
  let buf = Buffer.alloc(0);
  sock.on('data', d => { buf = Buffer.concat([buf, d]);
    for (;;) { if (buf.length < 2) return; let n = buf[1] & 127, o = 2; if (n === 126) { if (buf.length < 4) return; n = buf.readUInt16BE(2); o = 4; } else if (n === 127) { if (buf.length < 10) return; n = Number(buf.readBigUInt64BE(2)); o = 10; }
      if (buf.length < o + 4 + n) return; const m = buf.subarray(o, o + 4), b = Buffer.from(buf.subarray(o + 4, o + 4 + n)); for (let i = 0; i < n; i++) b[i] ^= m[i & 3];
      const op = buf[0] & 15; buf = buf.subarray(o + 4 + n); if (op === 1) text.push(b.toString()); else if (op === 2) binary[b[0]] = (binary[b[0]] ?? 0) + 1; } });
});
await new Promise(r => server.listen(0, '127.0.0.1', r));
const url = 'http://localhost:' + server.address().port + '/?stats';
const profile = mkdtempSync('/tmp/p');
const proc = spawn(chrome, ['--headless', '--no-sandbox', '--disable-gpu', '--remote-debugging-port=0', '--user-data-dir=' + profile, '--window-size=1280,900', '--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream', '--autoplay-policy=no-user-gesture-required', 'about:blank'], { stdio: 'ignore' });
for (let i = 0; i < 100 && !existsSync(profile + '/DevToolsActivePort'); i++) await wait(100);
const port = readFileSync(profile + '/DevToolsActivePort', 'utf8').split('\n')[0];
const page = (await (await fetch('http://127.0.0.1:' + port + '/json')).json()).find(t => t.type === 'page');
const ws = new WebSocket(page.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pending = new Map(), problems = [], logs = [];
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id) { pending.get(m.id)?.(m.result ?? m.error); return; }
  if (m.method === 'Runtime.exceptionThrown') problems.push(m.params.exceptionDetails.exception?.description?.split('\n')[0] ?? m.params.exceptionDetails.text);
  if (m.method === 'Runtime.consoleAPICalled' && ['error', 'warning'].includes(m.params.type)) logs.push(m.params.args.map(a => a.value ?? a.description).join(' '));
  if (m.method === 'Log.entryAdded' && m.params.entry.level === 'error') logs.push(m.params.entry.text); };
const cdp = (method, params = {}) => new Promise(r => { pending.set(++id, r); ws.send(JSON.stringify({ id, method, params })); });
const ev = async x => (await cdp('Runtime.evaluate', { expression: x, returnByValue: true, awaitPromise: true })).result?.value;
for (const d of ['Runtime', 'Log', 'Page']) await cdp(d + '.enable');
await cdp('Page.navigate', { url }); await wait(2500);
const dom = () => ev(`(() => { const s = id => document.getElementById(id); return { status: [s('status').style.display, s('status').textContent], tools: s('tools').className, buttons: [...document.querySelectorAll('#tools button')].map(b => b.id + ':' + (b.hidden || getComputedStyle(b).display === 'none' ? 'hidden' : 'shown') + ':' + b.className + ':' + b.getAttribute('aria-pressed')), filesOpen: s('files').className, files: s('files-list').innerText, surface: [s('surface').offsetWidth, s('surface').offsetHeight], screen: s('screen').getAttribute('style') } })()`);
const states = { connected: await dom() };
const mark = name => { const n = text.length; return () => { states[name] = text.slice(n); }; };
let done = mark('pointerCommands');
for (const [x, y] of [[300, 300], [400, 350]]) { await cdp('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y }); await wait(60); }
await cdp('Input.dispatchMouseEvent', { type: 'mousePressed', x: 400, y: 350, button: 'left', buttons: 1, clickCount: 1 });
await cdp('Input.dispatchMouseEvent', { type: 'mouseReleased', x: 400, y: 350, button: 'left', clickCount: 1 });
await cdp('Input.dispatchMouseEvent', { type: 'mouseWheel', x: 400, y: 350, deltaX: 0, deltaY: 120 }); await wait(400); done();
done = mark('keyCommands');
for (const [key, code, vk, t] of [['a', 'KeyA', 65, 'a'], ['Enter', 'Enter', 13, '\r'], ['ArrowLeft', 'ArrowLeft', 37]]) { await cdp('Input.dispatchKeyEvent', { type: t ? 'keyDown' : 'rawKeyDown', key, code, windowsVirtualKeyCode: vk, text: t }); await cdp('Input.dispatchKeyEvent', { type: 'keyUp', key, code, windowsVirtualKeyCode: vk }); }
await wait(300); done();
await ev("document.getElementById('files-btn').click()"); await wait(700); states.filesPanel = await dom(); await ev("document.getElementById('files-close').click()");
await ev("document.getElementById('kb-btn').click()"); await ev("document.getElementById('tp-btn').click()"); await wait(300); states.toggled = await dom();
done = mark('micCommands'); await ev("document.getElementById('mic-btn').click()"); await wait(2000); done(); states.micPackets = Object.fromEntries(Object.entries(binary).map(([k, v]) => [k, v > 20 ? 'many' : v]));
states.stats = Object.keys(await ev('window.voxlStats') ?? {});
sockets.forEach(s => s.destroy()); await wait(150); states.dropped = (await dom()).status; await wait(3500); states.reconnected = [opened > 1, (await dom()).status];
states.handshake = [...new Set(text.slice(0, 12))].sort(); states.requests = [...new Set(requests)].sort(); states.problems = problems; states.logs = [...new Set(logs)];
console.log(JSON.stringify(states, null, 1)); proc.kill(); process.exit(0);
