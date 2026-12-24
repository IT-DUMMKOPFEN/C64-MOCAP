const { app, BrowserWindow, protocol, ipcMain, dialog, shell, Menu, nativeTheme } = require('electron');
const path = require('path'), fs = require('fs'), os = require('os'), I18N = require('./i18n.js');
const ROOT = __dirname;
const MIME = { '.html':'text/html', '.js':'text/javascript', '.css':'text/css', '.wasm':'application/wasm', '.png':'image/png', '.md':'text/plain; charset=utf-8', '.asm':'text/plain; charset=utf-8' };
protocol.registerSchemesAsPrivileged([{ scheme:'mocap', privileges:{ standard:true, secure:true, supportFetchAPI:true, stream:true, corsEnabled:true } }]);
let win;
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
ipcMain.on('set', (_e, c) => { if (['de', 'en'].includes(c.lang)) conf.lang = c.lang; if (['dark', 'light'].includes(c.theme)) { conf.theme = c.theme; nativeTheme.themeSource = c.theme; }
  menu(); try { fs.writeFileSync(file('settings.json'), JSON.stringify(conf)); } catch { /* nicht schlimm */ } });
ipcMain.on('link', (_e, k) => { if (Object.hasOwn(LINKS, k)) shell.openExternal(LINKS[k]); });
ipcMain.handle('log', () => { if (!fs.existsSync(file('error.log'))) return false; shell.showItemInFolder(file('error.log')); return true; });
function create() {
  win = new BrowserWindow({ width:1240, height:860, minWidth:980, minHeight:700, icon: process.platform === 'linux' ? path.join(ROOT, 'logo.png') : undefined, backgroundColor: conf.theme === 'dark' ? '#16141f' : '#f6f5fb', title:'C64-MOCAP',
    webPreferences:{ preload:path.join(ROOT,'preload.js'), contextIsolation:true, sandbox:true, backgroundThrottling:false, spellcheck:false } });
  win.webContents.setWindowOpenHandler(() => ({ action:'deny' }));
  win.webContents.on('will-navigate', e => e.preventDefault());
  // Abstürze nicht stumm hinnehmen: protokollieren und neu starten
  const log = x => { try { fs.appendFileSync(file('error.log'), new Date().toISOString() + ' ' + x + '\n'); } catch { /* egal */ } };
  const w = win;
  w.webContents.on('render-process-gone', async (_e, d) => { log('Oberfläche beendet: ' + d.reason + ' ' + d.exitCode); if (d.reason === 'clean-exit' || d.reason === 'killed' || w.isDestroyed()) return;
    await dialog.showMessageBox(w, { type:'error', message:t('m_crash'), detail:t('m_crash2'), buttons:[t('m_reload')] }); if (!w.isDestroyed()) w.loadURL('mocap://app/index.html'); });
  let asking = false;
  w.on('unresponsive', async () => { log('Oberfläche reagiert nicht'); if (asking) return; asking = true;
    const r = await dialog.showMessageBox(w, { type:'warning', message:t('m_hang'), buttons:[t('m_wait'), t('m_reload')], defaultId:0, cancelId:0 }); asking = false; if (r.response === 1 && !w.isDestroyed()) { w.webContents.forcefullyCrashRenderer(); w.loadURL('mocap://app/index.html'); } });
  w.webContents.on('console-message', e => { if (e.level === 'error') log('Meldung: ' + e.message); });
  win.loadURL('mocap://app/index.html');
  if (process.env.MOCAP_PING) w.webContents.once('did-finish-load', () => fs.writeFileSync(process.env.MOCAP_PING, app.getVersion() + ' ' + process.arch)); // Lebenszeichen für test/package.sh
  if (global.MOCAP_HOOK) global.MOCAP_HOOK(win, app); // nur für test/start.js
}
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
ipcMain.handle('save', async (_e, name, data) => {
  const ext = path.extname(name).slice(1);
  const r = await dialog.showSaveDialog(win, { defaultPath: path.join(lastDir || app.getPath('downloads'), name), filters:[{ name: ext.toUpperCase(), extensions:[ext] }] });
  if (r.canceled) return null;
  await fs.promises.writeFile(r.filePath, typeof data === 'string' ? data : Buffer.from(data));
  lastDir = path.dirname(r.filePath); if (ext === 'prg') lastPrg = r.filePath;
  return r.filePath;
});
ipcMain.handle('open', () => lastPrg ? shell.openPath(lastPrg) : 'no file');   // PRG mit dem Standard-Emulator starten
