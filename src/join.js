'use strict';
// Join: gespeicherte Bewegungen (.mocap) zu einem Ablauf verbinden, mit SID und zwei Sprite-Texten
const $ = id => document.getElementById(id), PAL16 = ['#000000','#ffffff','#9f4e44','#6abfc6','#a057a3','#5cab5e','#50459b','#c9d487','#a1683c','#6d5412','#cb7e75','#626262','#898989','#9ae29b','#887ecb','#adadad'];
const conf = host.settings(); let lang = conf.lang, t = I18N.make(lang), ready = false;
const tpl = {}, src = {}, sexes = ['m', 'm', 'm'], colors = { cols: 1, tc: 14, bc: 7 };
let clips = [], order = [], uid = 0, enc = null, sim = null, used = [], calc = false;
const de = (x, n) => x.toLocaleString(lang === 'de' ? 'de-DE' : 'en-GB', { maximumFractionDigits: n, minimumFractionDigits: n }), short = s => Math.floor(s / 60) + ':' + String(Math.floor(s % 60)).padStart(2, '0');
const said = {}, say = (id, key, vars, err) => { said[id] = [key, vars, err]; $(id).textContent = key ? t(key, vars) : ''; $(id).classList.toggle('err', !!err); };
const oops = (id, e) => { if (e && e.key) say(id, 'e_' + e.key, e.vars, true); else { console.error(e); say(id, 'e_calc', { e: e && e.message || String(e) }, true); } };
const el = (n, cls, text) => { const e = document.createElement(n); if (cls) e.className = cls; if (text !== undefined) e.textContent = text; return e; };
const btn = (text, title, f, off) => { const b = el('button', 'sm', text); b.title = title; b.setAttribute('aria-label', title); b.disabled = !!off; b.onclick = e => { e.stopPropagation(); f(); }; return b; };

(async () => {
  for (const k of ['bonesj', 'polyj', 'bonesnj', 'polynj']) { tpl[k] = new Uint8Array(await (await fetch('c64/' + k + '.bin')).arrayBuffer()); src[k] = { de: await (await fetch('c64/' + k + '.asm')).text(), en: await (await fetch('c64/' + k + '.en.asm')).text() }; }
  for (const k in Poly.THEMES) $('th').add(new Option('', k));
  for (const id in colors) for (let i = 1; i < 16; i++) { const b = el('button'); b.style.background = PAL16[i]; b.setAttribute('role', 'radio'); b.setAttribute('aria-checked', i === colors[id]); b.onclick = () => { colors[id] = i; [...$(id).children].forEach((q, k) => q.setAttribute('aria-checked', k + 1 === i)); rebuild(); }; $(id).append(b); }
  ready = true; applyLang(); requestAnimationFrame(tick);
})();

// ---- Daten und Ablauf ----
const np = () => clips.length ? clips[0].m.np : 1, clip = id => clips.find(c => c.id === id);
async function add(files) {
  say('lmsg', ''); for (const f of files) try {
    if (/\.p?sid$/i.test(f.name)) { await loadSid(f); continue; }
    const m = Motion.unpack(await f.text()); if (clips.length && m.np !== np()) throw Sid.fail('people', { f: f.name, n: m.np, m: np() }); if (clips.length >= Core.MAXCLIPS) throw Sid.fail('manyclips', { n: Core.MAXCLIPS });
    const c = { id: ++uid, name: f.name.replace(/\.mocap$/i, ''), m }; clips.push(c); if (order.length < Core.MAXORDER) order.push({ id: c.id, n: 1 });
  } catch (e) { oops('lmsg', e); }
  lists(); rebuild();
}
$('load').onclick = () => $('df').click(); $('df').onchange = e => { const f = [...e.target.files]; e.target.value = ''; add(f); };
addEventListener('dragover', e => { e.preventDefault(); }); addEventListener('drop', e => { e.preventDefault(); if (e.dataTransfer.files.length) add([...e.dataTransfer.files]); });
const move = (a, b) => { if (b < 0 || b >= order.length || a === b) return; order.splice(b, 0, order.splice(a, 1)[0]); lists(); rebuild(); };
let drag = -1;
function lists() {
  $('clips').replaceChildren(...clips.map(c => { const l = el('li'), full = order.length >= Core.MAXORDER; l.append(el('b', '', c.name), el('span', 'mut', de(c.m.seconds, 1) + ' s'), el('span', 'grow'),
    btn(t('j_add'), t('j_add_t'), () => { order.push({ id: c.id, n: 1 }); lists(); rebuild(); }, full), btn('✕', t('j_del'), () => { clips = clips.filter(q => q !== c); order = order.filter(q => q.id !== c.id); lists(); rebuild(); })); return l; }));
  $('order').replaceChildren(...order.map((o, i) => { const c = clip(o.id), l = el('li'), n = el('input'); l.draggable = true; n.type = 'number'; n.min = 1; n.max = 255; n.value = o.n; n.setAttribute('aria-label', t('j_rep')); n.title = t('j_rep');
    n.onchange = () => { o.n = Math.max(1, Math.min(255, Math.round(+n.value) || 1)); n.value = o.n; total(); rebuild(); };
    l.append(el('span', 'num', i + 1 + '.'), el('b', '', c.name), el('span', 'grow'), n, el('span', 'mut', '×'), btn('↑', t('j_up'), () => move(i, i - 1), !i), btn('↓', t('j_down'), () => move(i, i + 1), i === order.length - 1), btn('✕', t('j_out'), () => { order.splice(i, 1); lists(); rebuild(); }));
    l.onclick = e => { if (e.target !== n) jump(i); }; l.ondragstart = e => { drag = i; e.dataTransfer.effectAllowed = 'move'; }; l.ondragover = e => { if (drag >= 0) { e.preventDefault(); l.classList.add('over'); } }; l.ondragleave = () => l.classList.remove('over'); l.ondragend = () => { drag = -1; }; l.ondrop = e => { if (drag < 0) return; e.preventDefault(); e.stopPropagation(); const a = drag; drag = -1; move(a, i); }; return l; }));
  total(); sexRow(); $('hint').hidden = clips.length > 0; mode();
}
function total() { $('total').textContent = order.length ? '– ' + short(order.reduce((a, o) => a + o.n * clip(o.id).m.seconds, 0)) : ''; }
function sexRow() { $('sexes').replaceChildren(...Array.from({ length: np() }, (_, p) => { const l = el('label'), s = el('select'); s.add(new Option(t('man'), 'm')); s.add(new Option(t('woman'), 'w')); s.value = sexes[p]; s.onchange = () => { sexes[p] = s.value; rebuild(); }; l.append(el('span', '', np() > 1 ? t('person', { n: p + 1 }) : t('model')), s); return l; })); }

// ---- Einstellungen ----
const pick = () => document.querySelector('[name=d]:checked').value, kind = () => /^bones/.test(pick()) ? 'bones' : 'poly';
function mode() { const p = kind() === 'poly'; document.querySelectorAll('.p').forEach(e => e.hidden = !p); document.querySelectorAll('.b').forEach(e => e.hidden = p); $('fal').hidden = pick() === 'box'; $('mode').textContent = '– ' + { bones: 'Bones', bonesp: 'Bones+', poly: 'Low Poly', box: t('poly39') }[pick()];
  const m = Core.topMax(kind(), np(), $('hd').value === '1', $('tw').checked); $('tt').maxLength = m; $('tleft').textContent = t('j_max', { n: m }); }
const opts = () => ({ kind: kind(), plus: pick() === 'bonesp', np: np(), sexes: sexes.slice(), sex: sexes[0], fast: pick() === 'box' ? 2 : +$('fa').value, theme: $('th').value, color: colors.cols, bigHead: $('hd').value === '1', level: $('lv').checked, flat: $('ff').checked, follow: $('fo').checked, mirror: $('mi').checked, size: +$('sz').value, up: +$('up').value, smooth: +$('sm').value });
for (const e of document.querySelectorAll('[name=d]')) e.onchange = () => { mode(); rebuild(); };
for (const i of ['sm', 'sz', 'up', 'fo', 'mi', 'lv', 'ff', 'fa', 'th', 'ts', 'bs']) $(i).onchange = () => rebuild();
for (const i of ['hd', 'tw']) $(i).onchange = () => { mode(); rebuild(); }; for (const i of ['tt', 'bt']) $(i).oninput = () => rebuild(400);

// ---- Hintergrundprozess ----
let worker = null, wid = 0, wait = {};
function ask(m, ms) { if (!worker) { worker = new Worker('worker.js'); worker.onmessage = e => { const q = wait[e.data.id]; delete wait[e.data.id]; if (q) { clearTimeout(q.dog); if (e.data.err) q.no(e.data.err); else q.ok(e.data); } }; worker.onerror = e => drop({ message: e.message || '?' }); }
  return new Promise((ok, no) => { const id = ++wid; wait[id] = { ok, no, dog: setTimeout(() => drop(Sid.fail('calcslow')), ms) }; worker.postMessage({ ...m, id }); }); }
function drop(err) { if (worker) worker.terminate(); worker = null; sent = ''; const w = wait; wait = {}; for (const k in w) { clearTimeout(w[k].dog); w[k].no(err); } }

// ---- Musik ----
let sid = null, sidRaw = null, sidErr = null, turn = 0, checking = false, ac = null, voice = null, loading = null;
function sidInfo() { $('sidi').classList.toggle('err', !!sidErr); $('sidx').hidden = !sidRaw; $('sndl').hidden = !sid; $('sidb').textContent = t(sidRaw ? 'sidother' : 'sidload');
  if (sidErr) { $('sidi').textContent = sidErr.key ? t('e_' + sidErr.key, sidErr.vars) : sidErr.message; return; } if (!sid) { $('sidi').textContent = t(checking ? 'sidcheck' : 'nomusic'); return; }
  const m = enc && enc.music, h = Sid.hex, s = (sid.name || t('untitled')) + (sid.author ? ' – ' + sid.author : '') + ', ' + de(sid.image.length / 1024, 1) + ' KB'; $('sidi').textContent = m ? m.base === m.from ? t('sid_at', { s, a: h(m.base) }) : t('sid_moved', { s, a: h(m.from), b: h(m.base) }) : t(sid.marks ? 'sid_can' : 'sid_fix', { s, a: h(sid.base) }); }
async function checkSid(song) { const me = ++turn; quiet(); sid = null; sidErr = null; checking = true; sidInfo(); buttons(); let s = null, err = null; try { s = (await ask({ job: 'sid', bytes: sidRaw, song }, 90000)).sid; } catch (e) { err = e; } if (me !== turn) return; checking = false; sid = s; sidErr = err; sidInfo(); rebuild(); music(); }
async function loadSid(f) { try { const raw = new Uint8Array(await f.arrayBuffer()), p = Sid.parse(raw); sidRaw = raw; $('song').replaceChildren(...Array.from({ length: p.songs }, (_, i) => new Option(i + 1, i + 1))); $('song').value = Math.min(p.songs, p.start); $('songl').hidden = p.songs < 2; await checkSid(+$('song').value); } catch (e) { noSid(e); } }
function noSid(err) { turn++; checking = false; quiet(); sid = sidRaw = null; sidErr = err || null; $('songl').hidden = true; sidInfo(); rebuild(); }
$('sidb').onclick = () => $('sf').click(); $('sf').onchange = e => { const f = e.target.files[0]; e.target.value = ''; if (f) loadSid(f); }; $('song').onchange = () => checkSid(+$('song').value); $('sidx').onclick = () => noSid();
function quiet() { if (voice) try { voice.stop(); } catch { /* schon aus */ } voice = null; }
// Musik zur Vorschau: läuft neben der Figur einfach weiter, wie auf dem C64
async function music() { if (!sid || !$('snd').checked || !playing) return quiet(); if (voice || loading === sid) return; const s = loading = sid;
  try { if (!s.pcm) s.pcm = (await ask({ job: 'listen', sid: { ...s, pcm: undefined }, seconds: 120, rate: 44100 }, 90000)).pcm; if (loading !== s) return; loading = null; if (s !== sid || !$('snd').checked || !playing || voice) return;
    ac = ac || new AudioContext(); await ac.resume(); const b = ac.createBuffer(1, s.pcm.length, 44100); b.copyToChannel(s.pcm, 0); voice = ac.createBufferSource(); voice.buffer = b; voice.loop = true; voice.connect(ac.destination); voice.start(); } catch (e) { if (loading === s) loading = null; $('snd').checked = false; oops('out', e); } }
$('snd').onchange = music;

// ---- Umrechnung ----
let timer = 0, version = 0, running = false, sent = '';
function rebuild(ms = 80) { clearTimeout(timer); version++; timer = setTimeout(convert, ms); buttons(); }
async function convert() {
  if (running) return; running = true;
  for (;;) { const v = version; used = clips.filter(c => order.some(o => o.id === c.id));
    if (!used.length) { enc = sim = null; say('out', ''); }
    else { calc = true; buttons(); say('out', 'calc'); const o = opts(), sections = [], sig = JSON.stringify([used.map(c => c.id)]);
      used.forEach((c, k) => c.m.sections.forEach(s => sections.push({ start: s.start, end: s.end, aspect: c.m.aspect, clip: k })));
      Object.assign(o, { sections, aspect: 1, sid: sid ? { ...sid, pcm: undefined } : null, join: { n: used.length, order: order.map(q => [used.findIndex(c => c.id === q.id), q.n]), top: { text: $('tt').value, color: colors.tc, wide: $('tw').checked, speed: +$('ts').value }, bottom: { text: $('bt').value, color: colors.bc, speed: +$('bs').value } } });
      o.tpl = tpl[Core.tplName(o.kind, o.np, o.join)].length; const S = sig === sent ? null : used.flatMap(c => c.m.sections).flatMap((s, sec) => s.people.flatMap((P, per) => P.map(q => ({ ...q, sec, per })))); sent = sig;
      try { const r = await ask({ job: 'convert', o, S }, 120000); if (v === version) { const f = place(); enc = r.enc; sim = new Core.Sim(enc); clock = f(); say('out', ''); } }
      catch (e) { if (v === version) { enc = sim = null; if (e && e.key === 'shortclip') e.vars = { n: used[e.vars.n - 1].name }; oops('out', e); } } }
    if (v === version) break; }
  running = calc = false; info(); buttons(); sidInfo();
}
// Beim Umrechnen an derselben Stelle weiterspielen
function place() { const f = enc && enc.join.ticks ? (clock % enc.join.ticks) / enc.join.ticks : 0; return () => Math.floor(f * enc.join.ticks); }
function buttons() { const off = !enc || calc || checking || running; for (const i of ['prg', 'asm']) $(i).disabled = off; $('play').disabled = $('pos').disabled = !sim; $('empty').hidden = !!enc; }
function info() {
  const rows = enc ? [[t('j_total'), short(enc.join.ticks / Core.PAL)], [t('j_stored'), de(enc.seconds, 1) + ' s'], [t('i_poses'), t('i_poses_v', { n: de(Core.PAL / enc.k, 1) })], [t('i_fps'), t('i_fps_v', { n: de(enc.fps, enc.fps < 10 ? 1 : 0) })], [t('i_size'), t('i_size_v', { n: de(enc.size / 1024, 1), p: Math.round(enc.bits.length / enc.stream.length * 100) })], [t('i_mem'), enc.bits.length > .97 * enc.room ? t('i_full') : t('i_mem_v', { t: short(enc.seconds * enc.room / enc.bits.length) })]] : ['j_total', 'j_stored', 'i_poses', 'i_fps', 'i_size', 'i_mem'].map(k => [t(k), '–']);
  $('info').replaceChildren(...rows.flatMap(([a, b]) => [el('dt', '', a), el('dd', '', b)]));
}
const fname = () => ((used[0] ? used[0].name : '').normalize('NFKD').replace(/[^A-Za-z0-9]+/g, '-').replace(/^-|-$/g, '').toLowerCase().slice(0, 8).replace(/-$/, '') || 'mocap') + '-join';
async function save(ext, data) { try { const p = await host.save(fname() + ext, data); if (p) { if (ext === '.prg') $('emu').hidden = false; say('out', 'saved', { p }); } } catch (e) { say('out', 'saveerr', { e: e.message }, true); } }
const tn = () => Core.tplName(enc.kind, enc.np, enc.join);
$('prg').onclick = () => save('.prg', Core.buildPRG(tpl[tn()], enc)); $('asm').onclick = () => save('.asm', Core.buildASM(src[tn()][lang], enc, fname(), lang));
$('emu').onclick = async () => { if (await host.open()) say('out', 'noemu', null, true); };

// ---- Vorschau: Figur im Tempo des C64, Texte 50 Bilder je Sekunde ----
const cg = $('c').getContext('2d'), id = cg.createImageData(352, 224), buf = new Uint8Array(256 * 192), RGB = PAL16.map(h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)));
let playing = true, clock = 0, frame = 0, lastT = 0, held = false;
function jump(i) { if (!sim || i >= enc.join.order.length) return; let n = 0; for (let k = 0; k < i; k++) n += enc.join.order[k][1] * enc.parts[enc.join.order[k][0]].steps * enc.k; clock = n; }
$('play').onclick = () => { playing = !playing; $('play').textContent = playing ? '❚❚' : '▶'; music(); };
$('pos').oninput = () => { if (sim) clock = +$('pos').value * (enc.join.ticks - 1); }; $('pos').onpointerdown = () => { held = true; }; addEventListener('pointerup', () => { held = false; });
function tick(now) {
  requestAnimationFrame(tick); const dt = Math.min(200, now - lastT) / 1000 * Core.PAL; lastT = now; if (playing && !held) { clock += dt; frame += dt; }
  id.data.fill(0); for (let i = 3; i < id.data.length; i += 4) id.data[i] = 255; const put = (x, y, c) => { const q = ((y + 12) * 352 + x + 16) * 4, k = RGB[c]; id.data[q] = k[0]; id.data[q+1] = k[1]; id.data[q+2] = k[2]; };
  if (sim) { const T = enc.join.ticks; clock %= T; sim.draw(buf, clock); const th = Poly.THEMES[enc.theme], pal = enc.kind === 'poly' ? [0, 1, 2, 3].map(c => th.c[th.code.indexOf(c)]) : [0, enc.cfg[0]];
    for (let y = 0; y < 192; y++) for (let x = 0; x < 256; x++) { const c = buf[y * 256 + x]; if (c) put(x + 32, y + 8, pal[c]); } Core.drawTexts(enc, Math.floor(frame), put);
    if (!held) $('pos').value = clock / T; $('time').textContent = short(clock / Core.PAL) + ' / ' + short(T / Core.PAL); const a = sim.entry(clock); [...$('order').children].forEach((l, i) => l.classList.toggle('now', i === a.n)); }
  else $('time').textContent = '';
  cg.putImageData(id, 0, 0);
}

// ---- Sprache und Tag/Nacht kommen vom Hauptfenster ----
function applyLang() {
  t = I18N.make(lang); document.documentElement.lang = lang; document.documentElement.dataset.theme = conf.theme;
  for (const e of document.querySelectorAll('[data-i]')) e.textContent = t(e.dataset.i); for (const e of document.querySelectorAll('[data-t]')) e.title = t(e.dataset.t); for (const e of document.querySelectorAll('[data-a]')) e.setAttribute('aria-label', t(e.dataset.a)); for (const e of document.querySelectorAll('[data-p]')) e.placeholder = t(e.dataset.p);
  for (const o of $('th').options) o.textContent = t('th_' + o.value); for (const q in colors) [...$(q).children].forEach((b, i) => { b.title = t('c' + (i + 1)); b.setAttribute('aria-label', b.title); });
  if (!ready) return; for (const k in said) say(k, ...said[k]); lists(); info(); sidInfo(); buttons();
}
host.onConf(c => { conf.theme = c.theme; lang = conf.lang = c.lang; applyLang(); });
