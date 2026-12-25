// Verbindung zum Programm in der Tauri-Fassung, dieselben Funktionen wie preload.js bei Electron
(() => {
  const T = window.__TAURI__, call = T.core.invoke, C = window.MOCAP_CONF; // MOCAP_CONF setzt src-tauri beim Öffnen des Fensters
  if (!C.lang) C.lang = /^de/i.test(navigator.language) ? 'de' : 'en'; if (!C.theme) C.theme = matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark';
  const log = m => call('log', { text: String(m) }).catch(() => {});
  addEventListener('error', e => log(e.message + ' ' + (e.filename || '') + ':' + e.lineno)); addEventListener('unhandledrejection', e => log(e.reason && (e.reason.stack || e.reason.message) || e.reason));
  window.host = {
    settings: () => ({ ...C }), set: c => { Object.assign(C, c); call('set', { lang: C.lang, theme: C.theme }); },
    onConf: f => T.event.listen('conf', e => { Object.assign(C, e.payload); f({ ...C }); }),
    save: async (name, data) => { const b = typeof data === 'string' ? new TextEncoder().encode(data) : data instanceof Uint8Array ? data : new Uint8Array(data); try { return await call('save', b, { headers: { 'x-name': encodeURIComponent(name) } }); } catch (e) { throw new Error(String(e)); } },
    open: () => call('open').then(() => '', e => String(e)), link: k => call('link', { k }), showLog: () => call('show_log'), join: () => call('join', { lang: C.lang, theme: C.theme }),
    confirm: text => call('ask', { text, no: C.lang === 'de' ? 'Abbrechen' : 'Cancel' }),
  };
})();
