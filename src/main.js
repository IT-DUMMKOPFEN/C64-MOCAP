const { app, BrowserWindow, protocol, ipcMain, dialog, shell, Menu, nativeTheme } = require('electron');
const path = require('path'), fs = require('fs'), os = require('os'), I18N = require('./i18n.js');
const ROOT = __dirname;
const MIME = { '.html':'text/html', '.js':'text/javascript', '.css':'text/css', '.wasm':'application/wasm', '.png':'image/png', '.md':'text/plain; charset=utf-8', '.asm':'text/plain; charset=utf-8' };
protocol.registerSchemesAsPrivileged([{ scheme:'mocap', privileges:{ standard:true, secure:true, supportFetchAPI:true, stream:true, corsEnabled:true } }]);
let win, joinWin = null;
// ---- Einstellungen: Sprache und Tag/Nacht ----
const LINKS = { repo:'https://github.com/IT-DUMMKOPFEN/C64-MOCAP', releases:'https://github.com/IT-DUMMKOPFEN/C64-MOCAP/releases', issues:'https://github.com/IT-DUMMKOPFEN/C64-MOCAP/issues' };
const file = n => path.join(app.getPath('userData'), n);
let conf = {};
const t = (k, v) => I18N.make(conf.lang)(k, v);
function loadConf() {
  let c = {}; try { c = JSON.parse(fs.readFileSync(file('settings.json'), 'utf8')) || {}; } catch { /* erster Start */ }
  conf = { lang: ['de', 'en'].includes(c.lang) ? c.lang : app.getLocale().startsWith('de') ? 'de' : 'en', theme: ['dark', 'light'].includes(c.theme) ? c.theme : nativeTheme.shouldUseDarkColors ? 'dark' : 'light' };
  nativeTheme.themeSource = conf.theme;
}
function menu() {
  if (process.platform === 'darwin') Menu.setApplicationMenu(Menu.buildFromTemplate([{ role:'appMenu' }, { role:'editMenu', label:t('m_edit') }, { role:'windowMenu', label:t('m_window') }]));
  else Menu.setApplicationMenu(null);
}
ipcMain.on('settings', e => { e.returnValue = { ...conf, version: app.getVersion().replace(/\.0$/, ''), system: 'C64-MOCAP ' + app.getVersion() + ' · ' + ({ darwin:'macOS', win32:'Windows', linux:'Linux' }[process.platform] || process.platform) + ' ' + (process.getSystemVersion ? process.getSystemVersion() : os.release()) + ' · ' + process.arch + ' · Electron ' + process.versions.electron }; });
ipcMain.on('set', (e, c) => { if (['de', 'en'].includes(c.lang)) conf.lang = c.lang; if (['dark', 'light'].includes(c.theme)) { conf.theme = c.theme; nativeTheme.themeSource = c.theme; }
  menu(); for (const w of BrowserWindow.getAllWindows()) if (w.webContents !== e.sender) w.webContents.send('conf', conf);
  try { fs.writeFileSync(file('settings.json'), JSON.stringify(conf)); } catch { /* nicht schlimm */ } });
ipcMain.on('link', (_e, k) => { if (Object.hasOwn(LINKS, k)) shell.openExternal(LINKS[k]); });
ipcMain.handle('log', () => { if (!fs.existsSync(file('error.log'))) return false; shell.showItemInFolder(file('error.log')); return true; });
// Beide Fenster gleich: abgeschottet, Abstürze werden protokolliert
function open(page, size, title) {
  const w = new BrowserWindow({ ...size, icon: process.platform === 'linux' ? path.join(ROOT, 'logo.png') : undefined, backgroundColor: conf.theme === 'dark' ? '#16141f' : '#f6f5fb', title,
    webPreferences:{ preload:path.join(ROOT,'preload.js'), contextIsolation:true, sandbox:true, backgroundThrottling:false, spellcheck:false } });
  w.webContents.setWindowOpenHandler(() => ({ action:'deny' }));
  w.webContents.on('will-navigate', e => e.preventDefault());
  // Abstürze nicht stumm hinnehmen: protokollieren und neu starten
  const log = x => { try { fs.appendFileSync(file('error.log'), new Date().toISOString() + ' ' + x + '\n'); } catch { /* egal */ } };
  w.webContents.on('render-process-gone', async (_e, d) => { log('Oberfläche beendet: ' + d.reason + ' ' + d.exitCode); if (d.reason === 'clean-exit' || d.reason === 'killed' || w.isDestroyed()) return;
    await dialog.showMessageBox(w, { type:'error', message:t('m_crash'), detail:t('m_crash2'), buttons:[t('m_reload')] }); if (!w.isDestroyed()) w.loadURL('mocap://app/' + page); });
  let asking = false;
  w.on('unresponsive', async () => { log('Oberfläche reagiert nicht'); if (asking) return; asking = true;
    const r = await dialog.showMessageBox(w, { type:'warning', message:t('m_hang'), buttons:[t('m_wait'), t('m_reload')], defaultId:0, cancelId:0 }); asking = false; if (r.response === 1 && !w.isDestroyed()) { w.webContents.forcefullyCrashRenderer(); w.loadURL('mocap://app/' + page); } });
  w.webContents.on('console-message', e => { if (e.level === 'error') log('Meldung: ' + e.message); });
  w.loadURL('mocap://app/' + page);
  return w;
}
function create() {
  const w = win = open('index.html', { width:1240, height:880, minWidth:980, minHeight:720 }, 'C64-MOCAP');
  w.on('closed', () => { if (joinWin) joinWin.close(); });
  if (process.env.MOCAP_PING) w.webContents.once('did-finish-load', () => fs.writeFileSync(process.env.MOCAP_PING, app.getVersion() + ' ' + process.arch)); // Lebenszeichen für test/package.sh
  if (global.MOCAP_HOOK) global.MOCAP_HOOK(w, app); // nur für test/start.js
}
ipcMain.on('join', () => { if (joinWin) { if (joinWin.isMinimized()) joinWin.restore(); return joinWin.focus(); }
  joinWin = open('join.html', { width:1360, height:920, minWidth:1000, minHeight:700 }, 'C64-MOCAP Join'); joinWin.on('closed', () => { joinWin = null; });
  if (global.MOCAP_JOIN) global.MOCAP_JOIN(joinWin); });
app.whenReady().then(() => {
  protocol.handle('mocap', async req => {
    const p = path.normalize(path.join(ROOT, decodeURIComponent(new URL(req.url).pathname)));
    if (!p.startsWith(ROOT + path.sep)) return new Response('', { status:403 });
    try { return new Response(await fs.promises.readFile(p), { headers:{ 'content-type': MIME[path.extname(p)] || 'application/octet-stream' } }); }
    catch { return new Response('', { status:404 }); }
  });
  loadConf(); menu();
  create();
  app.on('activate', () => { if (!BrowserWindow.getAllWindows().length) create(); });
});
app.on('window-all-closed', () => app.quit());
let lastDir = null, lastPrg = null;
ipcMain.handle('save', async (e, name, data) => {
  const ext = path.extname(name).slice(1);
  const r = await dialog.showSaveDialog(BrowserWindow.fromWebContents(e.sender) || win, { defaultPath: path.join(lastDir || app.getPath('downloads'), name), filters:[{ name: ext === 'mocap' ? 'C64-MOCAP' : ext === 'mocapjoin' ? 'C64-MOCAP Join' : ext.toUpperCase(), extensions:[ext] }] });
  if (r.canceled) return null;
  await fs.promises.writeFile(r.filePath, typeof data === 'string' ? data : Buffer.from(data));
  lastDir = path.dirname(r.filePath); if (ext === 'prg') lastPrg = r.filePath;
  return r.filePath;
});
ipcMain.handle('open', () => lastPrg ? shell.openPath(lastPrg) : 'no file');   // PRG mit dem Standard-Emulator starten
