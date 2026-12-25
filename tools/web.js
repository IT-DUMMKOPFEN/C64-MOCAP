// Stellt die Oberfläche für Tauri zusammen: src ohne die Electron-Teile, dafür mit src/host-tauri.js
const fs = require('fs'), path = require('path'), R = path.join(__dirname, '..'), from = path.join(R, 'src'), to = path.join(R, 'dist-web');
fs.rmSync(to, { recursive: true, force: true }); fs.cpSync(from, to, { recursive: true, filter: f => !['main.js', 'preload.js'].includes(path.relative(from, f)) });
for (const n of ['index.html', 'join.html']) { const f = path.join(to, n); let t = fs.readFileSync(f, 'utf8'); const a = "connect-src 'self'"; if (!t.includes(a) || !t.includes('<link rel="stylesheet"')) throw new Error(n);
  t = t.replace(a, a + ' ipc: http://ipc.localhost').replace('<link rel="stylesheet"', '<script src="host-tauri.js"></script><link rel="stylesheet"'); fs.writeFileSync(f, t); }
{ const f = path.join(to, 'i18n.js'); let t = fs.readFileSync(f, 'utf8'); for (const a of ['Electron (MIT) mit Chromium und Node.js', 'Electron (MIT) with Chromium and Node.js']) { if (!t.includes(a)) throw new Error('i18n: ' + a); t = t.replace(a, 'Tauri (MIT, Apache 2.0)'); } fs.writeFileSync(f, t); }
