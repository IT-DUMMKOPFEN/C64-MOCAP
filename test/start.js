// Startet die echte App und spielt sie durch: electron test/start.js [Ausgabeordner]
// Beide Sprachen, Tag/Nacht, Anleitung, Info, Umrechnung, SID, echte Erkennung am Demo-Video.
const fs = require('fs'), path = require('path'), { app, ipcMain } = require('electron'), R = path.join(__dirname, '..'), { pose } = require('./demo.js'), Motion = require('../src/data.js');
const OUT = path.resolve(process.env.MOCAP_OUT || path.join(R, 'out')), SHOTS = !!process.env.MOCAP_SHOTS; fs.mkdirSync(OUT, { recursive: true });
app.setPath('userData', fs.mkdtempSync(path.join(require('os').tmpdir(), 'mocap-')));
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required'); if (process.env.MOCAP_SOFT) { app.commandLine.appendSwitch('enable-unsafe-swiftshader'); app.commandLine.appendSwitch('use-angle', 'swiftshader'); }
let bad = 0; const lines = [], ok = (c, t) => { const l = (c ? 'ok      ' : 'FEHLER  ') + t; lines.push(l); console.log(l); if (!c) bad++; };
const finish = () => { fs.writeFileSync(path.join(OUT, 'test.log'), lines.join('\n') + '\n'); app.exit(bad ? 1 : 0); };
setTimeout(() => { ok(false, 'Zeit überschritten'); finish(); }, 560000);
// Das Join-Fenster: laden, ordnen, Texte, Musik, alle Figuren, speichern
async function joinTest(w, data, files, errs) { const wc = w.webContents, sl = t => new Promise(r => setTimeout(r, t)), js = c => wc.executeJavaScript(c, true), wait = async (c, ms = 30000) => { for (const t = Date.now(); Date.now() - t < ms;) { if (await js(c)) return true; await sl(100); } return false; };
  wc.on('console-message', e => { if (e.level === 'error') errs.push(e.message); }); if (wc.isLoading()) await new Promise(r => wc.once('did-finish-load', r)); wc.debugger.attach();
  const put = async (sel, f) => { const d = await wc.debugger.sendCommand('DOM.getDocument'), n = await wc.debugger.sendCommand('DOM.querySelector', { nodeId: d.root.nodeId, selector: sel }); await wc.debugger.sendCommand('DOM.setFileInputFiles', { nodeId: n.nodeId, files: f }); }, shot = async n => fs.writeFileSync(path.join(OUT, n + '.png'), (await wc.capturePage()).toPNG());
  ok(await wait('ready'), 'Join-Fenster geladen'); await put('#df', data); ok(await wait('enc&&!running&&clips.length===2'), 'Join: zwei Dateien geladen');
  await js(`$('tt').value='IT-DUMMKOPFEN';$('tt').oninput();$('bt').value='C64-MOCAP 0.6 +++ Grüße an alle C64-Fans! +++ Greetings to all C64 fans!';$('bt').oninput();order[1].n=3;order.push({id:1,n:1});lists();0`); await put('#sf', [path.join(R, 'examples/demo.sid')]);
  ok(await wait('enc&&enc.music&&enc.join.texts.top&&enc.join.order.length===3&&!running&&!checking'), 'Join: Ablauf, Texte und SID: ' + await js(`$('info').textContent`));
  const before = await js(`$('order').children[0].textContent`); await js(`$('order').children[0].querySelectorAll('button')[1].click();0`); await sl(200); ok(before.slice(2) !== (await js(`$('order').children[0].textContent`)).slice(2) && await wait('!running&&enc'), 'Join: Reihenfolge geändert');
  for (const d of ['bonesp', 'poly', 'box', 'bones']) { await js(`document.querySelector('[name=d][value=${d}]').click();0`); await sl(200); ok(await wait('enc&&!running'), 'Join ' + d + ' umgerechnet'); ok(await js(`document.body.scrollHeight<=innerHeight+1&&[...document.querySelectorAll('fieldset')].every(f=>f.scrollWidth<=f.clientWidth+1)`), 'Join ' + d + ': Layout passt'); await js('frame=330;clock=100;0'); await sl(150); await shot('join-' + d); }
  await js(`$('snd').click()`); ok(await wait('!!voice', 60000), 'Join: Musik läuft zur Vorschau'); await js(`$('snd').click()`);
  const n = files.length; await js(`$('prg').click()`); await wait(`/-join\\.prg/.test($('out').textContent)`); await js(`$('asm').click()`); await wait(`/-join\\.asm/.test($('out').textContent)`); ok(files.length === n + 2 && fs.statSync(files[n]).size > 9000 && fs.statSync(files[n+1]).size > 50000, 'Join: PRG und Quelltext gespeichert');
  w.close(); }
global.MOCAP_HOOK = win => { const wc = win.webContents, errs = [], sl = t => new Promise(r => setTimeout(r, t)), js = c => wc.executeJavaScript(c, true);
  wc.on('console-message', e => { if (e.level === 'error' && !/gl_context|GL Driver|Autofill/.test(e.message)) errs.push(e.message); });
  const shot = async n => fs.writeFileSync(path.join(OUT, n + '.png'), (await wc.capturePage()).toPNG());
  wc.once('did-finish-load', async () => { try {
    wc.debugger.attach(); const put = async (sel, f) => { const d = await wc.debugger.sendCommand('DOM.getDocument'), n = await wc.debugger.sendCommand('DOM.querySelector', { nodeId: d.root.nodeId, selector: sel }); await wc.debugger.sendCommand('DOM.setFileInputFiles', { nodeId: n.nodeId, files: [f] }); };
    const wait = async (c, ms = 20000) => { for (const t = Date.now(); Date.now() - t < ms;) { if (await js(c)) return true; await sl(100); } return false; };
    ok(await wait('ready'), 'Oberfläche geladen'); await js(`document.querySelector('[name=lg][value=de]').click()`);
    const gaps = () => js(`[...document.querySelectorAll('button,legend,option,dt,dd,dialog p,label>span')].filter(e=>!e.hidden&&!e.closest('[hidden]')&&!e.textContent.trim()&&!['anote'].includes(e.id)).map(e=>e.outerHTML.slice(0,80))`);
    for (const l of ['en', 'de']) { await js(`document.querySelector('[name=lg][value=${l}]').click()`); await sl(150); const g = await gaps(), T = await js(`$('pick').textContent+'|'+$('file').textContent+'|'+$('prg').textContent+'|'+$('hear').textContent`); ok(!g.filter(x => !/id="(go|hear)"|role="radio"/.test(x)).length && T === (l === 'en' ? 'Open video|No video loaded|Save PRG|▶ Listen' : 'Video öffnen|Kein Video geladen|PRG speichern|▶ Anhören'), l + ': alle Beschriftungen da ' + g.join(' ')); }
    for (const th of ['light', 'dark']) { await js(`if(conf.theme!=='${th}')$('theme').click()`); await sl(150); ok(await js(`document.documentElement.dataset.theme`) === th, 'Modus ' + th); }
    // Video mit künstlichen Messdaten: Umrechnung, Vorschau, Musik
    await put('#vf', path.join(R, 'examples/demo.mp4')); ok(await wait('v.videoWidth>0&&secs.length'), 'Video geladen (H.264)');
    const D = [[], []]; for (let i = 0; i < 400; i++) D.forEach((a, p) => { const q = pose((i + .5) / 25, p, 16 / 9, p ? .66 : .34); a.push({ t: q.t, lm: [...q.lm], w: [...q.w] }); });
    await js(`window.D=${JSON.stringify(D)};(()=>{const s=newSec(0,v.duration,[[.12,.02,.42,.96],[.46,.02,.42,.96],null]);D.forEach((S,p)=>s.got[p]={start:0,end:v.duration,rect:s.rects[p].slice(),cx:$('cx').value,S,id:++gid});secs=[s];sel=0;document.querySelector('[name=np][value="2"]').checked=true;np=2;sexes[0]='w';changed();v.currentTime=4.3;})();0`);
    ok(await wait('enc&&!calc'), 'Bones umgerechnet, 2 Personen'); await put('#sf', path.join(R, 'examples/demo.sid')); ok(await wait('sid&&enc&&enc.music&&!calc'), 'SID geladen und verschoben: ' + await js(`$('sidi').textContent`));
    for (const [d, l, th] of [['box', 'de', 'dark'], ['poly', 'en', 'light'], ['bones', 'en', 'dark'], ['bonesp', 'de', 'light'], ['poly', 'de', 'light']]) {
      await js(`document.querySelector('[name=lg][value=${l}]').click();if(conf.theme!=='${th}')$('theme').click();document.querySelector('[name=d][value=${d}]').click()`); await sl(200); ok(await wait('enc&&!calc&&!job'), d + ' umgerechnet'); await js('v.pause()'); await sl(300);
      const n = await js(`(()=>{const k=Core.tplName(enc.kind,enc.np);const p=Core.buildPRG(tpl[k],enc),a=Core.buildASM(src[k][lang],enc,fname(),lang);return [p.length,a.length,buf.some(x=>x)]})()`); ok(n[0] > 8000 && n[1] > 20000 && n[2], d + ': PRG ' + n[0] + ' Bytes, Quelltext ' + n[1] + ' Zeichen, Vorschau sichtbar');
      ok(await js(`document.body.scrollHeight<=innerHeight+1&&[...document.querySelectorAll('fieldset')].every(f=>f.scrollWidth<=f.clientWidth+1)`), d + ' ' + l + ': Layout passt ins Fenster'); await shot('app-' + d + '-' + l + '-' + th); }
    // Daten speichern und in Join zusammensetzen
    const files = []; ipcMain.removeHandler('save'); ipcMain.handle('save', (_e, n, d) => { const f = path.join(OUT, n); fs.writeFileSync(f, typeof d === 'string' ? d : Buffer.from(d)); files.push(f); return f; });
    await js(`$('dat').click()`); await wait(`/demo\\.mocap/.test($('out').textContent)`); ok(files.length === 1 && fs.statSync(files[0]).size > 100000, 'Daten gespeichert: ' + files.map(f => path.basename(f) + ' ' + Math.round(fs.statSync(f).size / 1024) + ' KB'));
    const copy = path.join(OUT, 'Tanz 2.mocap'); { const m = Motion.unpack(fs.readFileSync(files[0], 'utf8')); m.sections[0].end = 6; m.sections[0].people = m.sections[0].people.map(P => P.filter(q => q.t < 6)); fs.writeFileSync(copy, Motion.pack({ ...m, name: 'Tanz 2' })); }
    const jw = await new Promise(r => { global.MOCAP_JOIN = r; js(`$('bjoin').click()`); }); await joinTest(jw, [files[0], copy], files, errs);
    await js(`$('hear').click()`); ok(await wait('voice'), 'Hörprobe spielt'); await js(`$('hear').click()`);
    for (const l of ['de', 'en']) { await js(`document.querySelector('[name=lg][value=${l}]').click();$('bman').click()`); await sl(500); ok(await js(`$('man').open&&$('mbody').querySelectorAll('h2').length>10&&$('mbody').querySelectorAll('table').length>=3`), 'Anleitung ' + l); await shot('manual-' + l); await js(`$('man').close();$('binfo').click()`); await sl(300); ok(await js(`$('about').open&&/0\\.6/.test($('aver').textContent)&&$('asys').textContent.length>10`), 'Info ' + l + ': ' + await js(`$('asys').textContent`)); await shot('about-' + l); await js(`$('about').close()`); if (l === 'de') await js(`$('theme').click()`); }
    // echte Erkennung
    await js(`window.TESTFPS=2;document.querySelector('[name=np][value="1"]').click();$('cx').value='1';secs=[newSec(1,3,[[.12,.02,.42,.96],null,null])];sel=0;changed();$('go').click()`);
    const gl = await js('webgl()'); if (!gl) { ok(await wait(`!busy&&/WebGL/.test($('msg').textContent)`), 'kein WebGL auf diesem Rechner, die App meldet es: ' + await js(`$('msg').textContent`)); return finish(); }
    const done = await wait('!busy&&secs[0].got[0]', 240000), r = await js(`({m:$('msg').textContent,n:secs[0].got[0]?secs[0].got[0].S.filter(q=>q.lm).length:0,e:!!enc})`); ok(done && r.n > 0, 'Erkennung am Demo-Video: ' + r.n + ' Bilder erkannt, ' + r.m); await shot('detect');
    ok(!errs.length, 'keine Fehlermeldungen ' + errs.slice(0, 3).join(' | '));
  } catch (e) { ok(false, String(e && e.stack || e)); } finish(); }); };
app.getVersion = () => require('../package.json').version; require('../src/main.js');
