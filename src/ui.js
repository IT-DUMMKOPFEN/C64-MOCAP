'use strict';
let lang = 'de', hasFile = false, ready = false, t = I18N.make('de');
const $ = id => document.getElementById(id), v = $('v'), ov = $('ov');
const PAL16 = ['#000000','#ffffff','#9f4e44','#6abfc6','#a057a3','#5cab5e','#50459b','#c9d487','#a1683c','#6d5412','#cb7e75','#626262','#898989','#9ae29b','#887ecb','#adadad'];
let url = null, name = 'mocap', secs = [], sel = 0, enc = null, sim = null, color = 1, busy = false, cancel = false, tpl = {}, src = {}, pose = null, last = null, clock = 0, trk = null;
const fmt = t => { t = Math.max(0, t || 0); return Math.floor(t / 60) + ':' + (t % 60).toFixed(1).padStart(4, '0').replace('.', lang === 'de' ? ',' : '.'); };
const short = t => fmt(t).replace(/[,.].*/, '');
const de = (x, n) => x.toLocaleString(lang === 'de' ? 'de-DE' : 'en-GB', { maximumFractionDigits: n, minimumFractionDigits: n });
// Meldungen merken sich Schlüssel und Werte, damit ein Sprachwechsel sie neu schreibt
const said = {}, say = (id, key, vars, err) => { said[id] = [key, vars, err]; $(id).textContent = key ? t(key, vars) : ''; $(id).className = err ? 'err' : ''; };
const msg = (key, vars, err) => say('msg', key, vars, err);
const why = e => e && e.key ? t('e_' + e.key, e.vars) : e && e.message || String(e), oops = (id, e) => e && e.key ? say(id, 'e_' + e.key, e.vars, true) : say(id, why(e), null, true);
const fault = (key, vars) => Sid.fail(key, vars);

(async () => {
  for (const k of ['bones', 'poly', 'bonesn', 'polyn']) { tpl[k] = new Uint8Array(await (await fetch('c64/' + k + '.bin')).arrayBuffer()); src[k] = { de: await (await fetch('c64/' + k + '.asm')).text(), en: await (await fetch('c64/' + k + '.en.asm')).text() }; }
  for (const k in Poly.THEMES) $('th').add(new Option('', k));
  for (let i = 1; i < 16; i++) { const b = document.createElement('button'); b.style.background = PAL16[i]; b.setAttribute('role', 'radio');
    b.setAttribute('aria-checked', i === color); b.onclick = () => { color = i; [...$('cols').children].forEach((q, k) => q.setAttribute('aria-checked', k + 1 === i)); if (enc) Core.setLook(enc, opts()); }; $('cols').append(b); }
  ready = true; applyLang(); requestAnimationFrame(tick);
})();

// ---- Abschnitte ----
// {start,end,rects:[[x,y,b,h] 0..1 oder null je Person], got:[{start,end,rect,cx,S} je Person]}
const PCOL = ['#f2a93b', '#5cc8e0', '#a4d65e']; let np = 1, per = 0; const sexes = ['m', 'm', 'm'];
const people = () => [...Array(np).keys()], newSec = (start, end, rects) => ({ start, end, rects: rects ? rects.map(r => r && r.slice()) : [null, null, null], got: [] });
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const validP = (s, p) => { const g = s.got[p]; return g && same(g.rect, s.rects[p]) && g.cx === $('cx').value && s.start >= g.start - .06 && s.end <= g.end + .06; };
const valid = s => people().every(p => validP(s, p));
const cur = () => secs[sel];
function drawSecs() {
  const D = v.duration || 1; $('segs').replaceChildren(...secs.map((s, i) => { const d = document.createElement('div'); d.className = i === sel ? 'sel' : ''; d.style.left = s.start / D * 100 + '%'; d.style.width = (s.end - s.start) / D * 100 + '%'; d.textContent = secs.length > 1 ? i + 1 : ''; d.dataset.i = i;
    d.title = t('section', { n: i + 1, a: fmt(s.start), b: fmt(s.end) }); for (const k of ['l', 'r']) { const h = document.createElement('i'); h.className = k; d.append(h); } return d; }));
  const s = cur(); if (s) { if (document.activeElement !== $('t0')) $('t0').value = s.start.toFixed(1); if (document.activeElement !== $('t1')) $('t1').value = s.end.toFixed(1); }
  $('sinfo').textContent = secs.length > 1 ? t('sectionof', { n: sel + 1, m: secs.length }) : '';
  $('capr').textContent = !s ? '' : np > 1 ? (people().every(p => s.rects[p]) ? t('cap_ok') : t('cap_draw', { n: per + 1 })) : s.rects[0] ? t('cap_in') : t('cap_free');
  $('prow').hidden = np < 2; $('pers').replaceChildren(...people().map(p => { const l = document.createElement('label'), i = document.createElement('input'), z = document.createElement('span'), b = document.createElement('b'); i.type = 'radio'; i.name = 'per'; i.checked = p === per; i.onchange = () => { per = p; drawSecs(); buttons(); }; b.style.background = PCOL[p]; z.append(b, t('person', { n: p + 1 })); l.append(i, z); return l; }));
  $('who').textContent = np > 1 ? t('person', { n: per + 1 }) + ':' : ''; document.querySelector('[name=sx][value=' + sexes[per] + ']').checked = true;
}
function changed() { const s = cur(); secs.sort((a, b) => a.start - b.start); sel = Math.max(0, secs.indexOf(s)); drawSecs(); buttons(); rebuild(); }
$('add').onclick = () => { const D = v.duration, full = secs.length === 1 && cur().end - cur().start > D - .3; let a = v.currentTime; if (a > D - 1) a = 0;
  const s = newSec(a, Math.min(D, a + Math.max(2, Math.min(10, D / 6))), cur() && cur().rects); if (full) { s.got = cur().got.slice(); secs = []; } secs.push(s); sel = secs.length - 1; changed(); };
$('del').onclick = () => { if (secs.length > 1) { secs.splice(sel, 1); sel = Math.max(0, sel - 1); changed(); } };
$('rdel').onclick = () => { cur().rects[per] = null; changed(); };
$('rall').onclick = () => { const r = cur().rects; secs.forEach(s => s.rects = r.map(q => q && q.slice())); changed(); };
for (const e of document.querySelectorAll('[name=np]')) e.onchange = () => { np = +e.value; per = 0; changed(); };
function setT(k, t) { const s = cur(); if (!s || !isFinite(t)) return; if (k === 'start') s.start = Math.max(0, Math.min(s.end - .3, t)); else s.end = Math.min(v.duration, Math.max(s.start + .3, t)); changed(); }
$('t0').onchange = () => { $('t0').blur(); setT('start', +$('t0').value); }; $('t1').onchange = () => { $('t1').blur(); setT('end', +$('t1').value); };
$('s0').onclick = () => setT('start', v.currentTime); $('s1').onclick = () => setT('end', v.currentTime);
$('cx').onchange = () => { buttons(); rebuild(); };
let drag = null;
$('tl').onpointerdown = e => {
  if (busy || !v.duration) return; const box = $('tl').getBoundingClientRect(), t = (e.clientX - box.left) / box.width * v.duration, d = e.target.closest('#segs div');
  drag = { x: e.clientX, w: box.width, kind: 'seek' }; if (d) { sel = +d.dataset.i; const s = cur(); drag = { ...drag, kind: e.target.className === 'l' ? 'l' : e.target.className === 'r' ? 'r' : 'move', a: s.start, b: s.end, s, moved: false }; drawSecs(); buttons(); }
  if (drag.kind === 'seek' || drag.kind === 'move') v.currentTime = Math.max(0, Math.min(v.duration - .05, t)); $('tl').setPointerCapture(e.pointerId); };
$('tl').onpointermove = e => { if (!drag) return; const box = $('tl').getBoundingClientRect(), dt = (e.clientX - drag.x) / drag.w * v.duration, D = v.duration, s = drag.s;
  if (Math.abs(e.clientX - drag.x) > 3) drag.moved = true; if (!drag.moved) return;
  if (drag.kind === 'l') { s.start = Math.max(0, Math.min(s.end - .3, drag.a + dt)); v.currentTime = s.start; } else if (drag.kind === 'r') { s.end = Math.min(D, Math.max(s.start + .3, drag.b + dt)); v.currentTime = Math.max(0, s.end - .05); }
  else if (drag.kind === 'move' && drag.b - drag.a < D - .3) { const q = Math.max(-drag.a, Math.min(D - drag.b, dt)); s.start = drag.a + q; s.end = drag.b + q; } else v.currentTime = Math.max(0, Math.min(D - .05, (e.clientX - box.left) / box.width * D)); drawSecs(); };
$('tl').onpointerup = $('tl').onpointercancel = () => { const d = drag; drag = null; if (d && d.moved && d.kind !== 'seek') changed(); };
// Rahmen im Video
let rd = null;
const vpos = e => { const b = ov.getBoundingClientRect(), k = Math.min(b.width / v.videoWidth, b.height / v.videoHeight), w = v.videoWidth * k, h = v.videoHeight * k; return [(e.clientX - b.left - (b.width - w) / 2) / w, (e.clientY - b.top - (b.height - h) / 2) / h].map(q => Math.max(0, Math.min(1, q))); };
ov.onpointerdown = e => { if (busy || !v.videoWidth || !cur()) return; v.pause(); rd = { a: vpos(e), b: null }; ov.setPointerCapture(e.pointerId); };
ov.onpointermove = e => { if (rd) rd.b = vpos(e); };
ov.onpointerup = ov.onpointercancel = () => { const r = rd; rd = null; if (!r || !r.b) return; const q = [Math.min(r.a[0], r.b[0]), Math.min(r.a[1], r.b[1]), Math.abs(r.a[0] - r.b[0]), Math.abs(r.a[1] - r.b[1])]; if (q[2] < .04 || q[3] < .08) return; cur().rects[per] = q.map(z => +z.toFixed(4)); const n = people().find(p => !cur().rects[p]); if (np > 1 && n !== undefined) per = n; changed(); };

// ---- Video laden ----
$('pick').onclick = () => $('vf').click();
$('vf').onchange = e => { if (e.target.files[0]) load(e.target.files[0]); e.target.value = ''; };
addEventListener('dragover', e => { e.preventDefault(); $('vbox').classList.add('over'); });
addEventListener('dragleave', () => $('vbox').classList.remove('over'));
addEventListener('drop', e => { e.preventDefault(); $('vbox').classList.remove('over'); const f = e.dataTransfer.files[0]; if (f) /\.p?sid$/i.test(f.name) ? loadSid(f) : load(f); });
function load(f) {
  if (busy) return;
  if (url) URL.revokeObjectURL(url);
  url = URL.createObjectURL(f); name = f.name.replace(/\.[^.]+$/, ''); v.src = url; secs = []; enc = sim = null; $('drop').hidden = true; $('empty').hidden = false;
  $('file').textContent = f.name; hasFile = true; buttons(); drawSecs(); msg('loading');
}
v.onloadedmetadata = () => { if (!v.videoWidth) return bad(); secs = [newSec(0, v.duration)]; sel = 0; per = 0; $('vbox').classList.add('can'); drawSecs(); buttons(); info(); msg('ready', { w: v.videoWidth, h: v.videoHeight, d: () => fmt(v.duration) }); };
v.onerror = () => { if (v.src) bad(); };
function bad() { msg('badvideo', null, true); $('go').disabled = true; }
$('play').onclick = () => v.paused ? v.play() : v.pause();
v.onended = () => { if (sim) { v.currentTime = trk.map[0].t0; v.play().catch(() => {}); } };
v.onplay = v.onpause = () => $('play').textContent = v.paused ? '▶' : '❚❚';
function buttons() { const r = v.readyState > 0 && url && secs.length > 0, open = secs.filter(s => !valid(s)).length;
  $('go').disabled = !r; $('go').textContent = t(busy ? 'cancel' : !open && r ? 'goagain' : open < secs.length ? 'gorest' : 'go');
  $('play').disabled = !r || busy; for (const i of ['prg', 'asm']) $(i).disabled = !enc || busy || calc || checking; $('dat').disabled = !r || busy || open > 0; for (const i of ['pick', 'cx']) $(i).disabled = busy; for (const i of ['t0', 't1', 's0', 's1', 'add', 'find']) $(i).disabled = busy || !r; document.querySelectorAll('[name=np],[name=per]').forEach(e => e.disabled = busy);
  $('del').disabled = busy || secs.length < 2; $('rdel').disabled = busy || !r || !cur().rects[per]; $('rall').disabled = busy || !r || secs.length < 2 || !cur().rects.some(q => q); }

// ---- Erkennung ----
const webgl = () => { const g = document.createElement('canvas').getContext('webgl2'); if (!g) return false; const x = g.getExtension('WEBGL_lose_context'); if (x) x.loseContext(); return true; };
async function engine() {
  if (!pose && !webgl()) throw fault('webgl');
  if (!pose) { pose = new Pose({ locateFile: f => 'pose/' + f }); pose.onResults(r => { last = r; }); }
  pose.setOptions({ modelComplexity: +$('cx').value, smoothLandmarks: false, enableSegmentation: false, minDetectionConfidence: 0.5, minTrackingConfidence: 0.5 });
  await limit(pose.initialize(), 90000, 'pose');
}
const seek = t => new Promise((ok, no) => { const to = setTimeout(() => { v.removeEventListener('seeked', f); no(fault('seek')); }, 20000);
  const f = () => { clearTimeout(to); ok(); }; v.addEventListener('seeked', f, { once: true }); v.currentTime = t; });
let gid = 0;
// Bleibt die Erkennung stehen (z. B. Grafikspeicher weg), wird sie nach 30 s sauber abgebrochen statt ewig zu warten
const limit = (p, ms, key) => { let t; return Promise.race([p, new Promise((_, no) => { t = setTimeout(() => no(fault(key)), ms); })]).finally(() => clearTimeout(t)); };
const detect = async im => { last = null; clock += 40; await limit(pose.send({ image: im }, clock), window.TESTFPS ? 90000 : 30000, 'stuck'); return last && last.poseLandmarks && last.poseWorldLandmarks ? last : null; };
// Rahmen automatisch: Person finden, abdecken, nächste suchen - an mehreren Stellen des Abschnitts
async function findPeople(s) {
  const W = v.videoWidth, H = v.videoHeight, sc = Math.min(1.5, 800 / Math.max(W, H)), im = document.createElement('canvas'); im.width = Math.round(W * sc); im.height = Math.round(H * sc);
  const g = im.getContext('2d'), sets = [], n = Math.min(5, Math.max(2, Math.ceil((s.end - s.start) / .5))); let most = 0;
  for (let i = 0; i < n && !cancel; i++) {
    await seek(Math.min(v.duration - .01, s.start + (i + .5) / n * (s.end - s.start))); g.drawImage(v, 0, 0, im.width, im.height); const got = [];
    while (got.length < np && !cancel) { pose.reset(); const r = await detect(im); if (!r) break;
      const P = r.poseLandmarks.filter((p, k) => (p.visibility ?? 1) > .3 || k === 23 || k === 24).map(p => ({ x: p.x, y: Math.min(1, p.y) })); if (P.length < 8) break; const xs = P.map(p => p.x), ys = P.map(p => p.y), b = [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)], h = b[3] - b[1], core = [11, 12, 23, 24].reduce((a, k) => a + r.poseLandmarks[k].x / 4, 0);
      if (h < .12 || got.some(q => Math.abs(q.core - core) < .15 * h * H / W)) break;
      got.push({ b, core, h }); const m = .05 * h * H / W; g.fillStyle = '#808080'; g.fillRect((b[0] - m) * im.width, (b[1] - .14 * h) * im.height, (b[2] - b[0] + 2 * m) * im.width, (h * 1.2) * im.height); }
    most = Math.max(most, got.length); if (got.length === np) sets.push(got.sort((a, b) => a.core - b.core));
    $('pg').value = (i + 1) / n; msg('searching', { p: Math.round((i + 1) / n * 100) });
  }
  pose.reset(); if (cancel) return false;
  if (!sets.length) { msg(most === 1 ? 'found1' : most ? 'foundn' : 'found0', { n: most }, true); return false; }
  const mid = people().map(p => sets.reduce((a, q) => a + q[p].core / sets.length, 0));
  people().forEach(p => { const B = sets.map(q => q[p]), h = Math.max(...B.map(q => q.h)), mx = .1 * h * H / W; let x0 = Math.min(...B.map(q => q.b[0])) - mx, x1 = Math.max(...B.map(q => q.b[2])) + mx; const y0 = Math.min(...B.map(q => q.b[1])) - .16 * h, y1 = Math.max(...B.map(q => q.b[3])) + .08 * h;
    if (p) x0 = Math.max(x0, mid[p] - .7 * (mid[p] - mid[p-1])); if (p < np - 1) x1 = Math.min(x1, mid[p] + .7 * (mid[p+1] - mid[p])); // Nachbarn heraushalten
    x0 = Math.max(0, x0); x1 = Math.min(1, x1); const a = Math.max(0, y0), b = Math.min(1, y1); s.rects[p] = [x0, a, x1 - x0, b - a].map(z => +z.toFixed(4)); });
  return true;
}
async function run(job) {
  busy = true; cancel = false; enc = sim = null; $('empty').hidden = false; v.pause(); buttons(); $('pg').hidden = false; $('pg').value = 0; msg('starting'); let ok = false;
  try { await engine(); ok = await job(); if (cancel) msg('cancelled'); } catch (e) { console.error(e); msg('detecterr', { e: () => why(e) }, true); try { pose && pose.close(); } catch { /* war schon weg */ } pose = null; }
  busy = false; $('pg').hidden = true; drawSecs(); buttons(); await convert(); return ok;
}
$('find').onclick = () => run(async () => { const s = cur(); if (await findPeople(s)) msg(np > 1 ? 'framesok' : 'frameok'); });
$('go').onclick = async () => {
  if (busy) { cancel = true; return; }
  await run(async () => {
    if (np > 1) for (const s of secs) if (people().some(p => !s.rects[p])) { sel = secs.indexOf(s); if (!await findPeople(s)) return false; drawSecs(); }
    let todo = secs.flatMap(s => people().filter(p => !validP(s, p)).map(p => ({ s, p }))); if (!todo.length) todo = secs.flatMap(s => people().map(p => ({ s, p })));
    const FPS = window.TESTFPS || 25, count = s => Math.max(1, Math.floor((s.end - s.start) * FPS)), total = todo.reduce((a, q) => a + count(q.s), 0), T0 = performance.now(); let done = 0; const poor = [];
    for (const { s, p } of todo) { if (cancel) return false;
      pose.reset(); sel = secs.indexOf(s); per = p; drawSecs();
      const rect = s.rects[p], [rx, ry, rw, rh] = rect || [0, 0, 1, 1], pw = rw * v.videoWidth, ph = rh * v.videoHeight, sc = Math.min(rect ? 2 : 1, 640 / Math.max(pw, ph)), n = count(s);
      const im = document.createElement('canvas'); im.width = Math.max(16, Math.round(pw * sc)); im.height = Math.max(16, Math.round(ph * sc)); const g = im.getContext('2d'), S = []; let found = 0;
      for (let i = 0; i < n && !cancel; i++) {
        const at = Math.min(v.duration - .01, s.start + (i + 0.5) / FPS); await seek(at); g.drawImage(v, rx * v.videoWidth, ry * v.videoHeight, pw, ph, 0, 0, im.width, im.height);
        const q = { t: at, lm: null, w: null }, r = await detect(im);
        if (r) { found++;
          q.lm = new Float32Array(132); q.w = new Float32Array(99);
          r.poseLandmarks.forEach((z, k) => q.lm.set([rx + z.x * rw, ry + z.y * rh, z.z, z.visibility ?? 1], k * 4));
          r.poseWorldLandmarks.forEach((z, k) => q.w.set([z.x, z.y, z.z], k * 3)); }
        S.push(q); overlay([[q, p]]); done++;
        if (done % 5 === 1) { const f = done / total, rest = (performance.now() - T0) / done * (total - done) / 1000; $('pg').value = f; $('head').style.left = at / v.duration * 100 + '%'; msg(np > 1 ? 'progressp' : 'progress', { n: p + 1, p: Math.round(f * 100), t: short(rest) }); }
      }
      if (!cancel) { s.got[p] = { start: s.start, end: s.end, rect: rect && rect.slice(), cx: $('cx').value, S, id: ++gid }; if (found < S.length * .25) poor.push([np > 1 ? p + 1 : 0, secs.length > 1 ? secs.indexOf(s) + 1 : 0]); }
    }
    per = 0;
    if (cancel) return false;
    if (poor.length) msg(poor[0][0] || poor[0][1] ? 'poorat' : 'poor', { l: () => poor.map(([p, n]) => [p && t('person', { n: p }), n && t('wsec', { n })].filter(Boolean).join(', ')).join('; ') }, true); else msg(np > 1 ? 'donen' : 'done1', { n: np });
    return true;
  });
  if (enc) { v.currentTime = secs[trk.map[0].sec].start; v.play().catch(() => {}); }
};

// ---- Musik ----
let sid = null, sidRaw = null, sw = null, sq = {}, sn = 0, ac = null, voice = null, sidTurn = 0, checking = false;
// Aufträge an einen eigenen Hintergrundprozess, getrennt von der Umrechnung
function ask(m, ms) { if (!sw) { sw = new Worker('worker.js'); sw.onmessage = e => { const q = sq[e.data.id]; delete sq[e.data.id]; if (q) e.data.err ? q.no(e.data.err) : q.ok(e.data); }; sw.onerror = e => dropSw({ message: e.message || '?' }); }
  const id = ++sn; return limit(new Promise((ok, no) => { sq[id] = { ok, no }; sw.postMessage({ ...m, id }); }), ms, 'slow').catch(e => { if (sq[id]) dropSw(e); throw e; }); }
function dropSw(err) { if (sw) sw.terminate(); sw = null; const q = sq; sq = {}; for (const k in q) q[k].no(err); }
function quiet() { if (voice) { voice.onended = null; try { voice.stop(); } catch { /* schon aus */ } } voice = null; $('hear').textContent = t('hear'); }
let sidErr = null;
function sidInfo(err) {
  sidErr = err || null; $('sidi').className = err ? 'err' : ''; $('hear').hidden = !sid; $('sidx').hidden = !sidRaw; $('sidb').textContent = t(sidRaw ? 'sidother' : 'sidload'); if (err) { $('sidi').textContent = why(err); return; } if (!sid) { $('sidi').textContent = t(checking ? 'sidcheck' : 'nomusic'); return; }
  const m = enc && enc.music, h = Sid.hex, s = (sid.name || t('untitled')) + (sid.author ? ' – ' + sid.author : '') + ', ' + de(sid.image.length / 1024, 1) + ' KB';
  $('sidi').textContent = m ? m.base === m.from ? t('sid_at', { s, a: h(m.base) }) : t('sid_moved', { s, a: h(m.from), b: h(m.base) }) : t(sid.marks ? 'sid_can' : 'sid_fix', { s, a: h(sid.base) });
}
async function checkSid(song) {
  const turn = ++sidTurn; quiet(); sid = null; checking = true; buttons(); sidInfo();
  try { const r = await ask({ job: 'sid', bytes: sidRaw, song }, 90000); if (turn !== sidTurn) return; sid = r.sid; checking = false; sidInfo(); }
  catch (e) { if (turn !== sidTurn) return; checking = false; sidInfo(e); }
  checking = false; buttons(); rebuild();
}
async function loadSid(f) {
  try { const raw = new Uint8Array(await f.arrayBuffer()), p = Sid.parse(raw); sidRaw = raw; $('song').replaceChildren(...Array.from({ length: p.songs }, (_, i) => new Option(i + 1, i + 1))); $('song').value = Math.min(p.songs, p.start); $('songl').hidden = p.songs < 2; await checkSid(+$('song').value); }
  catch (e) { sidTurn++; checking = false; quiet(); sid = sidRaw = null; $('songl').hidden = true; sidInfo(e); rebuild(); }
}
$('sidb').onclick = () => $('sf').click(); $('sf').onchange = e => { if (e.target.files[0]) loadSid(e.target.files[0]); e.target.value = ''; };
$('song').onchange = () => checkSid(+$('song').value);
$('sidx').onclick = () => { sidTurn++; checking = false; quiet(); sid = sidRaw = null; $('songl').hidden = true; sidInfo(); rebuild(); };
$('hear').onclick = async () => { if (voice) return quiet(); const s = sid; if (!s) return; $('hear').disabled = true; $('hear').textContent = t('moment');
  try { if (!s.pcm) s.pcm = (await ask({ job: 'listen', sid: { ...s, pcm: undefined }, seconds: 90, rate: 44100 }, 60000)).pcm; if (s !== sid) return; ac = ac || new AudioContext(); await ac.resume(); const b = ac.createBuffer(1, s.pcm.length, 44100); b.copyToChannel(s.pcm, 0); quiet(); voice = ac.createBufferSource(); voice.buffer = b; voice.connect(ac.destination); voice.onended = quiet; voice.start(); $('hear').textContent = t('stop'); }
  catch (e) { quiet(); sidInfo(e); } finally { $('hear').disabled = false; if (!voice) $('hear').textContent = t('hear'); } };

// ---- Umrechnung ----
const pick = n => document.querySelector('[name=' + n + ']:checked').value, plus = () => pick('d') === 'bonesp', kind = () => /^bones/.test(pick('d')) ? 'bones' : 'poly', box = () => ({ box: 2, mini: 3, shadow: 5 })[pick('d')] || 0, polys = () => t({ 2: 'poly39', 3: 'poly31', 5: 'shadow' }[box()]);
function mode() { const p = kind() === 'poly'; document.querySelectorAll('.p').forEach(e => e.hidden = !p); document.querySelectorAll('.b').forEach(e => e.hidden = p); const th = p && box() !== 5; document.querySelectorAll('.pe').forEach(e => e.hidden = !th); document.querySelectorAll('.be').forEach(e => e.hidden = th); $('fal').hidden = !!box(); $('dblr').hidden = np > 1; $('mode').textContent = box() ? '– ' + polys() : p ? '– Low Poly' : plus() ? '– Bones+' : '– Bones'; }
const opts = () => ({ kind: kind(), plus: plus(), np, sexes, sex: sexes[0], fast: box() || +$('fa').value, low: $('hh').checked, theme: $('th').value, color, bigHead: $('hd').value === '1', level: $('lv').checked, flat: $('ff').checked, follow: $('fo').checked, mirror: $('mi').checked, scan: $('sc').checked, size: +$('sz').value, up: +$('up').value, dbl: np === 1 ? $('dbl').value : '', smooth: +$('sm').value, part: $('pt').value });
let timer = 0, worker = null, job = null, next = false, jobId = 0, sentSig = '', waiters = [], calc = false;
function rebuild() { clearTimeout(timer); timer = setTimeout(convert, 80); }
const settle = () => { const w = waiters; waiters = []; w.forEach(f => f()); };
function show(err) { if (sid) sidInfo(); $('empty').hidden = !!enc; if (err) oops('out', err); else say('out', ''); info(); buttons(); }
function endJob() { if (job) clearTimeout(job.dog); job = null; calc = false; }
function dropWorker() { if (worker) worker.terminate(); worker = null; sentSig = ''; }
// Rechnet im Hintergrund. Es läuft höchstens eine Rechnung; spätere Änderungen werden zusammengefasst.
function convert() {
  clearTimeout(timer); const done = new Promise(r => waiters.push(r));
  if (busy || !secs.length) { info(); settle(); return done; }
  const miss = secs.filter(s => !valid(s));
  if (miss.length) { next = false; jobId++; enc = sim = null; show(); if (miss.length < secs.length) say('out', 'todo', { l: miss.map(s => secs.indexOf(s) + 1).join(', ') }, true); settle(); return done; }
  if (job) { next = true; return done; }
  const o = opts(), T = tpl[Core.tplName(o.kind, np)], sig = JSON.stringify([np, secs.map(s => people().map(p => s.got[p].id))]); o.sexes = sexes.slice(); o.tpl = T.length;
  Object.assign(o, { aspect: v.videoWidth / v.videoHeight, sections: secs.map(s => ({ start: s.start, end: s.end })), sid });
  if (!worker) { worker = new Worker('worker.js'); worker.onmessage = e => result(e.data); worker.onerror = e => { console.error(e.message); dropWorker(); endJob(); enc = sim = null; show(fault('calc', { e: e.message || '?' })); settle(); }; }
  if (o.sid && o.sid.pcm) o.sid = { ...o.sid, pcm: undefined };
  job = { id: ++jobId, o }; calc = true;
  job.dog = setTimeout(() => { dropWorker(); endJob(); enc = sim = null; show(fault('calcslow')); settle(); }, 60000);
  worker.postMessage({ job: 'convert', id: job.id, o, S: sig === sentSig ? null : secs.flatMap((s, n) => people().flatMap(p => s.got[p].S.map(q => ({ ...q, sec: n, per: p })))) }); sentSig = sig;
  say('out', 'calc'); buttons(); return done;
}
function result(r) {
  const current = job && r.id === job.id && r.id === jobId; endJob();
  if (next) { next = false; convert(); return; }
  if (!current) { buttons(); settle(); return; }
  if (r.err) { enc = sim = null; show(r.err); }
  else try { trk = r.trk; enc = r.enc; Core.setLook(enc, opts()); sim = new Core.Sim(enc); show(); } catch (e) { console.error(e); enc = sim = null; show(e); }
  settle();
}
for (const e of document.querySelectorAll('[name=d]')) e.onchange = () => { mode(); rebuild(); };
for (const e of document.querySelectorAll('[name=sx]')) e.onchange = () => { sexes[per] = e.value; if (np === 1) sexes.fill(e.value); rebuild(); };
for (const i of ['pt', 'sm', 'sz', 'up', 'fo', 'mi', 'sc', 'hh', 'lv', 'ff', 'hd', 'fa', 'dbl']) $(i).onchange = rebuild;
$('th').onchange = () => { if (enc) Core.setLook(enc, opts()); };
// Was wurde vom Körper erkannt? Ohne Angabe ist die ganze Figur zu sehen
function parts() {
  const seen = enc && trk && trk.seen || [], one = $('pt').value === 'auto' && trk && enc ? secs.flatMap((s, n) => people().map(p => { const q = seen.find(q => q.sec === n && q.per === p); return [q ? q.part : 'whole', [np > 1 && t('person', { n: p + 1 }), secs.length > 1 && t('wsec', { n: n + 1 })].filter(Boolean).join(', ')]; })) : [];
  const all = one.every(q => q[0] === one[0][0]); $('ptis').textContent = !one.length ? '' : t('pt_is', { l: all ? t('pt_' + one[0][0]) : one.slice(0, 6).map(([k, w]) => w + ' ' + t('pt_' + k)).join('; ') + (one.length > 6 ? ' …' : '') });
}
function info() {
  parts();
  const rows = enc ? [[t('i_len'), de(enc.seconds, 1) + ' s'], [t('i_poses'), t('i_poses_v', { n: de(Core.PAL / enc.k, 1) })], [t('i_fps'), t('i_fps_v', { n: de(enc.fps, enc.fps < 10 ? 1 : 0) })], [t('i_size'), t('i_size_v', { n: de(enc.size / 1024, 1), p: Math.round(enc.bits.length / enc.stream.length * 100) })], [t('i_mem'), enc.bits.length > .97 * enc.room ? t('i_full') : t('i_mem_v', { t: short(enc.seconds * enc.room / enc.bits.length) })], [t('i_dev'), t('i_dev_v', { n: de(enc.rms, 2) })], ...($('lv').checked ? [[t('i_jumps'), String(trk.jumps)]] : [])]
    : ['i_len', 'i_poses', 'i_fps', 'i_size', 'i_mem', 'i_dev'].map(k => [t(k), '–']);
  $('info').replaceChildren(...rows.flatMap(([a, b]) => { const x = document.createElement('dt'), y = document.createElement('dd'); x.textContent = a; y.textContent = b; return [x, y]; }));
}
const fname = () => (name.normalize('NFKD').replace(/[^A-Za-z0-9]+/g, '-').replace(/^-|-$/g, '').toLowerCase().slice(0, 6).replace(/-$/, '') || 'mocap') + (enc.np > 1 ? (enc.kind === 'bones' ? enc.plus ? '-bonp' : '-bone' : { 2: '-39p', 3: '-31p', 5: '-sha' }[box()] || '-poly') + enc.np : enc.kind === 'bones' ? enc.plus ? '-bonesp' : '-bones' : (sexes[0] === 'm' ? '-man' : '-fra') + ({ 2: '39', 3: '31', 5: 'sha' }[box()] || (sexes[0] === 'm' ? 'n' : 'u')));
async function save(ext, data, as) { try { const p = await host.save(as || fname() + ext, data); if (p) { if (ext === '.prg') $('emu').hidden = false; say('out', 'saved', { p }); } } catch (e) { say('out', 'saveerr', { e: e.message }, true); } }
$('prg').onclick = () => save('.prg', Core.buildPRG(tpl[Core.tplName(enc.kind, enc.np)], enc));
$('asm').onclick = () => save('.asm', Core.buildASM(src[Core.tplName(enc.kind, enc.np)][lang], enc, fname(), lang));
// Nur die erkannte Bewegung, für Join. Figur, Größe und Farben bleiben offen.
$('dat').onclick = () => save('.mocap', Motion.pack({ name, aspect: v.videoWidth / v.videoHeight, np, part: $('pt').value, sections: secs.map(s => ({ start: s.start, end: s.end, people: people().map(p => s.got[p].S.filter(q => q.t >= s.start - .001 && q.t <= s.end + .001)) })) }), (name.replace(/[^\p{L}\p{N}._ -]+/gu, ' ').trim() || 'mocap') + '.mocap');
$('bjoin').onclick = () => host.join();
$('emu').onclick = async () => { const e = await host.open(); if (e) { say('out', 'noemu', null, true); } };

// ---- Anzeige ----
const og = ov.getContext('2d');
// list: [[Messung, Person], ...]
function overlay(list) {
  const W = v.videoWidth, H = v.videoHeight; if (!W) return; if (ov.width !== W || ov.height !== H) { ov.width = W; ov.height = H; }
  og.clearRect(0, 0, W, H); const lw = Math.max(2, H / 180), rects = cur() ? people().map(p => cur().rects[p]) : [];
  if (rd && rd.b) rects[per] = [Math.min(rd.a[0], rd.b[0]), Math.min(rd.a[1], rd.b[1]), Math.abs(rd.a[0] - rd.b[0]), Math.abs(rd.a[1] - rd.b[1])];
  if (rects.some(r => r)) { og.fillStyle = '#0009'; og.fillRect(0, 0, W, H); for (const r of rects) if (r) og.clearRect(r[0] * W, r[1] * H, r[2] * W, r[3] * H);
    rects.forEach((r, p) => { if (!r) return; og.strokeStyle = np > 1 ? PCOL[p] : '#fff'; og.lineWidth = np > 1 && p === per ? lw * 1.8 : lw; og.strokeRect(r[0] * W, r[1] * H, r[2] * W, r[3] * H);
      if (np > 1) { const f = Math.max(12, H / 26); og.fillStyle = PCOL[p]; og.fillRect(r[0] * W, r[1] * H, f * 1.3, f * 1.3); og.fillStyle = '#111'; og.font = '600 ' + f + 'px sans-serif'; og.fillText(p + 1, r[0] * W + f * .36, r[1] * H + f); } }); }
  const E = [[11,12],[11,13],[13,15],[12,14],[14,16],[11,23],[12,24],[23,24],[23,25],[25,27],[27,29],[29,31],[24,26],[26,28],[28,30],[30,32]];
  const see = (s, k) => s.lm[k*4+3] > .4 && s.lm[k*4+1] < 1.02, all = $('pt').value === 'whole';
  for (const [s, p] of list) { if (!s || !s.lm) continue; og.lineWidth = lw; og.strokeStyle = PCOL[p]; og.beginPath();
    for (const [a, b] of E) { if (!all && b > 24 && !(see(s, a) && see(s, b))) continue; og.moveTo(s.lm[a*4] * W, s.lm[a*4+1] * H); og.lineTo(s.lm[b*4] * W, s.lm[b*4+1] * H); } og.stroke(); }
}
const cg = $('c').getContext('2d'), id = cg.createImageData(320, 200), buf = new Uint8Array(256 * 192), rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
function tick() {
  requestAnimationFrame(tick); const now = v.currentTime;
  if (!busy && url && v.duration) { $('head').style.left = now / v.duration * 100 + '%'; $('time').textContent = fmt(now) + ' / ' + fmt(v.duration); }
  let k = secs.findIndex(s => now >= s.start - .02 && now <= s.end + .02);
  if (sim && !busy && !drag && !v.paused && !v.seeking) { const m = trk.map.find(q => q.sec === k), end = m ? m.t0 + (m.n - 1) * enc.k / Core.PAL : 0; // nur Abschnitte abspielen
    if (!m || now >= end - .01) { const n = trk.map.find(q => q.t0 > now) || trk.map[0]; v.currentTime = n.t0; } }
  id.data.fill(0); for (let i = 3; i < id.data.length; i += 4) id.data[i] = 255;
  const T = sim && k >= 0 ? sim.tickOf(k, now) : -1;
  if (T >= 0) { sim.draw(buf, T); const th = Poly.THEMES[enc.theme] , pal = enc.ink ? [null, 1, 1, 1].map(c => c && rgb(PAL16[color])) : enc.kind === 'poly' ? [null, 1, 2, 3].map(c => c && rgb(PAL16[th.c[th.code.indexOf(c)]])) : [null, rgb(PAL16[color])];
    for (let y = 0; y < 192; y++) for (let x = 0; x < 256; x++) { const c = buf[y * 256 + x]; if (c) { const q = ((y + 8) * 320 + x + 32) * 4; id.data[q] = pal[c][0]; id.data[q+1] = pal[c][1]; id.data[q+2] = pal[c][2]; } } }
  cg.putImageData(id, 0, 0);
  if (!busy) { const list = []; if (k >= 0) for (const p of people()) if (validP(secs[k], p)) { const q = secs[k].got[p].S; let lo = 0, hi = q.length - 1; while (lo < hi) { const m = (lo + hi) >> 1; if (q[m].t < now) lo = m + 1; else hi = m; } if (q[lo] && Math.abs(q[lo].t - now) < 0.2) list.push([q[lo], p]); } overlay(list); }
}

// ---- Sprache, Tag/Nacht, Anleitung und Info ----
const conf = host.settings(); const manuals = {};
function applyLang() {
  t = I18N.make(lang); document.documentElement.lang = lang;
  for (const e of document.querySelectorAll('[data-i]')) e.textContent = t(e.dataset.i);
  for (const e of document.querySelectorAll('[data-t]')) e.title = t(e.dataset.t);
  for (const e of document.querySelectorAll('[data-a]')) e.setAttribute('aria-label', t(e.dataset.a));
  for (const o of $('th').options) o.textContent = t('th_' + o.value);
  [...$('cols').children].forEach((b, i) => { b.title = t('c' + (i + 1)); b.setAttribute('aria-label', b.title); });
  document.querySelectorAll('[name=lg]').forEach(e => e.checked = e.value === lang); applyTheme();
  if (!ready) return; if (hasFile === false) $('file').textContent = t('nofile');
  for (const id in said) say(id, ...said[id]); mode(); drawSecs(); buttons(); info(); sidInfo(sidErr); $('hear').textContent = t(voice ? 'stop' : 'hear'); about(); if ($('man').open) showManual();
}
function applyTheme() { document.documentElement.dataset.theme = conf.theme; const d = conf.theme === 'dark'; $('theme').textContent = d ? '☀' : '☾'; $('theme').title = t(d ? 'day' : 'night'); $('theme').setAttribute('aria-label', $('theme').title); }
$('theme').onclick = () => { conf.theme = conf.theme === 'dark' ? 'light' : 'dark'; applyTheme(); host.set({ theme: conf.theme }); };
for (const e of document.querySelectorAll('[name=lg]')) e.onchange = () => { lang = conf.lang = e.value; host.set({ lang }); applyLang(); };
function about() { $('aver').textContent = t('a_ver', { v: conf.version }); $('asys').textContent = conf.system; }
$('binfo').onclick = () => { $('anote').textContent = ''; $('about').showModal(); };
for (const b of document.querySelectorAll('[data-link]')) b.onclick = () => host.link(b.dataset.link);
$('alog').onclick = async () => { if (!await host.showLog()) $('anote').textContent = t('a_logno'); };
for (const d of [$('about'), $('man')]) { d.querySelector('.x').onclick = () => d.close(); d.onclick = e => { if (e.target === d) d.close(); }; }
// Kleiner Markdown-Aufbau für die Anleitung: Überschriften, Listen, Tabellen, Absätze, fett und Code
function markdown(text) {
  const out = document.createDocumentFragment(), el = (n, s) => { const e = document.createElement(n); if (s !== undefined) for (const q of s.split(/(\*\*[^*]+\*\*|`[^`]+`)/)) { if (!q) continue; if (q.startsWith('**')) { const b = document.createElement('b'); b.textContent = q.slice(2, -2); e.append(b); } else if (q[0] === '`' && q.length > 1) { const c = document.createElement('code'); c.textContent = q.slice(1, -1); e.append(c); } else e.append(q); } return e; };
  const L = text.split(/\r?\n/); let i = 0, n = 0;
  while (i < L.length) { const l = L[i]; let m;
    if (!l.trim()) { i++; continue; }
    if ((m = /^(#{1,3}) (.*)/.exec(l))) { const h = el('h' + m[1].length, m[2]); h.id = 'm' + n++; out.append(h); i++; continue; }
    if (/^\|/.test(l)) { const T = el('table'); let k = 0; while (i < L.length && /^\|/.test(L[i])) { if (!/^\|[ -|]+\|$/.test(L[i]) || !/--/.test(L[i])) { const r = el('tr'); for (const c of L[i].slice(1, -1).split('|')) r.append(el(k ? 'td' : 'th', c.trim())); T.append(r); k++; } i++; } out.append(T); continue; }
    if ((m = /^(- |\d+\. )/.exec(l))) { const u = el(l[0] === '-' ? 'ul' : 'ol'); while (i < L.length && /^(- |\d+\. )/.test(L[i])) u.append(el('li', L[i++].replace(/^(- |\d+\. )/, ''))); out.append(u); continue; }
    if (/^```/.test(l)) { const p = document.createElement('pre'); i++; while (i < L.length && !/^```/.test(L[i])) p.append(L[i++] + '\n'); i++; out.append(p); continue; }
    let p = l; i++; while (i < L.length && L[i].trim() && !/^(#|\||- |\d+\. |```)/.test(L[i])) p += ' ' + L[i++]; out.append(el('p', p)); }
  return out;
}
async function showManual() {
  const k = lang; if (!manuals[k]) manuals[k] = await (await fetch('manual/' + k + '.md')).text(); if (k !== lang) return; $('mbody').replaceChildren(markdown(manuals[k]));
  $('mtoc').replaceChildren(...[...$('mbody').querySelectorAll('h2')].map(h => { const b = document.createElement('button'); b.textContent = h.textContent; b.onclick = () => h.scrollIntoView({ behavior: 'smooth' }); return b; })); $('mbody').scrollTop = 0;
}
$('bman').onclick = async () => { await showManual(); if (!$('man').open) $('man').showModal(); };
addEventListener('keydown', e => { if (e.key === 'F1') { e.preventDefault(); $('bman').click(); } });
lang = conf.lang; applyLang();
