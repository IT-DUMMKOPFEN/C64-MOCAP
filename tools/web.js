// Stellt die Oberfläche für Tauri zusammen: src nach dist-web, dazu die Verbindung zum Programm (src/host.js)
const fs = require('fs'), path = require('path'), R = path.join(__dirname, '..'), from = path.join(R, 'src'), to = path.join(R, 'dist-web');
fs.rmSync(to, { recursive: true, force: true }); fs.cpSync(from, to, { recursive: true });
for (const n of ['index.html', 'join.html']) { const f = path.join(to, n); let t = fs.readFileSync(f, 'utf8'); const a = "connect-src 'self'"; if (!t.includes(a) || !t.includes('<link rel="stylesheet"')) throw new Error(n);
  t = t.replace(a, a + ' ipc: http://ipc.localhost').replace('<link rel="stylesheet"', '<script src="host.js"></script><link rel="stylesheet"'); fs.writeFileSync(f, t); }
