'use strict';
// Join: gespeicherte Bewegungen (.mocap) zu einem Ablauf verbinden, mit SID und zwei Sprite-Texten
const $ = id => document.getElementById(id), PAL16 = ['#000000','#ffffff','#9f4e44','#6abfc6','#a057a3','#5cab5e','#50459b','#c9d487','#a1683c','#6d5412','#cb7e75','#626262','#898989','#9ae29b','#887ecb','#adadad'];
const conf = host.settings(); let lang = conf.lang, t = I18N.make(lang), ready = false;
const tpl = {}, src = {}, sexes = ['m', 'm', 'm'], colors = { cols: 1, tc: 14, bc: 7 };
// Verlauf je Stelle: oberer Text, unterer Text, Figur, Streifen
const grads = { tg: ['mred', 'plain'], bg: ['mblue', 'plain'], rg: ['mgreen', 'plain'], sg: ['mpurple', 'plain'], ug: ['mblue', 'dither4'] };
let clips = [], order = [], font = null, uid = 0, dirty = false, enc = null, sim = null, used = [], calc = false;
const de = (x, n) => x.toLocaleString(lang === 'de' ? 'de-DE' : 'en-GB', { maximumFractionDigits: n, minimumFractionDigits: n }), short = s => Math.floor(s / 60) + ':' + String(Math.floor(s % 60)).padStart(2, '0');
const said = {}, say = (id, key, vars, err) => { said[id] = [key, vars, err]; $(id).textContent = key ? t(key, vars) : ''; $(id).classList.toggle('err', !!err); };
const oops = (id, e) => { if (e && e.key) say(id, 'e_' + e.key, e.vars, true); else { console.error(e); say(id, 'e_calc', { e: e && e.message || String(e) }, true); } };
const low = id => id === 'cols' ? 0 : 1, setCol = (id, i) => { colors[id] = i; [...$(id).children].forEach((q, k) => q.setAttribute('aria-checked', k + low(id) === i)); }; // die Figur darf auch schwarz sein
const el = (n, cls, text) => { const e = document.createElement(n); if (cls) e.className = cls; if (text !== undefined) e.textContent = text; return e; };
const btn = (text, title, f, off) => { const b = el('button', 'sm', text); b.title = title; b.setAttribute('aria-label', title); b.disabled = !!off; b.onclick = e => { e.stopPropagation(); f(); }; return b; };

(async () => {
  for (const k of ['bonesj', 'polyj', 'bonesnj', 'polynj', 'polyjx', 'polynjx']) { tpl[k] = new Uint8Array(await (await fetch('c64/' + k + '.bin')).arrayBuffer()); src[k] = { de: await (await fetch('c64/' + k + '.asm')).text(), en: await (await fetch('c64/' + k + '.en.asm')).text() }; }
  for (const k of [...Object.keys(Poly.THEMES), ...Poly.DARK]) $('th').add(new Option('', k)); for (const k of Objects.ROUTES) $('fd').add(new Option('', k));
  for (const id in colors) { for (let i = low(id); i < 16; i++) { const b = el('button'); b.style.background = PAL16[i]; b.setAttribute('role', 'radio'); b.onclick = () => { setCol(id, i); if (id === 'cols') { mode(); fxChanged(); } rebuild(); }; $(id).append(b); } setCol(id, colors[id]); }
  for (const id in grads) $(id).onclick = () => choose(id);
  base = grab(); ready = true; applyLang(); requestAnimationFrame(tick);
})();

// ---- Daten und Ablauf ----
const np = () => clips.length ? clips[0].m.np : 1, clip = id => clips.find(c => c.id === id);
async function add(files) {
  say('lmsg', ''); for (const f of files) try {
    if (/\.p?sid$/i.test(f.name)) { await loadSid(f); continue; } if (/\.mocapjoin$/i.test(f.name)) { await openProject(f); continue; } if (/\.png$/i.test(f.name)) { await loadFont(f); continue; }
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
    const star = el('span', 'fxm', '★'); star.title = t('j_own'); star.hidden = !o.own; l.append(el('span', 'num', i + 1 + '.'), el('b', '', c.name), star, el('span', 'mut fig', o.own && o.own.set.ef ? looks()[o.own.set.ef] : ''), el('span', 'grow'), n, el('span', 'mut', '×'), btn('↑', t('j_up'), () => move(i, i - 1), !i), btn('↓', t('j_down'), () => move(i, i + 1), i === order.length - 1), btn('✕', t('j_out'), () => { order.splice(i, 1); lists(); rebuild(); }));
    l.onclick = e => { if (e.target === n) return; jump(i); if (edit !== o) forWhom(o); }; l.ondragstart = e => { drag = i; e.dataTransfer.effectAllowed = 'move'; }; l.ondragover = e => { if (drag >= 0) { e.preventDefault(); l.classList.add('over'); } }; l.ondragleave = () => l.classList.remove('over'); l.ondragend = () => { drag = -1; }; l.ondrop = e => { if (drag < 0) return; e.preventDefault(); e.stopPropagation(); const a = drag; drag = -1; move(a, i); }; return l; }));
  total(); sexRow(); fxList(); $('hint').hidden = clips.length > 0; mode();
}
function total() { $('total').textContent = order.length ? '– ' + short(order.reduce((a, o) => a + o.n * clip(o.id).m.seconds, 0)) : ''; }
function sexRow() { $('sexes').replaceChildren(...Array.from({ length: np() }, (_, p) => { const l = el('label'), s = el('select'); s.add(new Option(t('man'), 'm')); s.add(new Option(t('woman'), 'w')); s.value = sexes[p]; s.onchange = () => { sexes[p] = s.value; rebuild(); }; l.append(el('span', '', np() > 1 ? t('person', { n: p + 1 }) : t('model')), s); return l; })); }

// ---- Einstellungen ----
const pick = () => document.querySelector('[name=d]:checked').value, kind = () => /^bones/.test(pick()) ? 'bones' : 'poly';
const looks = () => ({ bones: 'Bones', bonesp: 'Bones+', poly: 'Low Poly', box: t('poly39s'), mini: t('poly31s'), shadow: t('shadow') });
// Figur des Eintrags, der gerade im Kasten steht, und alle Figuren des Ablaufs
const shape = () => edit && $('ef').value || pick(), shapes = () => { const S = order.map(o => (o === edit ? $('ef').value : o.own && o.own.set.ef) || pick()); return S.length ? S : [pick()]; };
function mode() { const e0 = shape(), p = !/^bones/.test(e0) && e0 !== 'shadow'; document.querySelectorAll('.pe').forEach(e => e.hidden = !p); document.querySelectorAll('.be').forEach(e => e.hidden = p);
  const S = shapes(), knob = S.some(q => /^bones/.test(q)), pure = knob && new Set(S).size === 1; $('efr').hidden = !edit; $('sexes').hidden = pure; $('hdr').hidden = !knob; $('fol').hidden = !pure; $('hhl').hidden = kind() === 'bones'; $('falr').hidden = pick() !== 'poly'; for (const o of $('ez').options) o.disabled = /^bones/.test(e0) && (o.value === 'half' || o.value === 'both');
  $('mode').textContent = '– ' + (new Set(S).size > 1 ? t('j_mix') : { ...looks(), box: t('poly39'), mini: t('poly31') }[S[0]]);
  const m = Core.topMax(pure ? 'bones' : 'poly', np(), $('hd').value === '1', $('tw').checked, $('tm').value === 'run'); $('tt').maxLength = m; $('tleft').textContent = t('j_max', { n: m });
  for (const [k, c] of [['t', 'tc'], ['b', 'bc']]) { const q = $(k + 'm').value, g = q === 'pulse' || q === 'run'; $(k + 'g').hidden = !g; $(c).hidden = g; $(k + 'vl').hidden = q === 'solid'; }
  $('g_rainbow_s').hidden = !$('g_rainbow').checked; $('rg').hidden = p;
  const tun = $('g_tunnel').value, fly = $('g_fly').value, str = $('g_stripes').checked && !tun; // was sich nicht verträgt, ist gesperrt
  for (const i of ['g_organ', 'g_rainbow', 'g_stripes']) $(i).disabled = !!tun; $('g_pulse').disabled = !!tun || str; for (const i of ['rg', 'rv', 'sg', 'sv', 'sd']) $(i).disabled = !!tun; $('g_stripes_s').hidden = !str; if (tun) $('g_rainbow_s').hidden = true;
  $('g_tunnel_s').hidden = !tun; $('ug').hidden = $('ua').checked; $('g_fly_s').hidden = !fly || fly === 'ball'; $('fpr').hidden = !/^whirl/.test($('fd').value); $('dblr').hidden = np() > 1;
  const dark = p ? $('th').value === 'schwarz' : colors.cols === 0, note = tun ? 'fx_tunnel' : str && $('g_pulse').checked ? 'fx_pulse' : dark && !str && !$('g_rainbow').checked ? 'fx_dark' : ''; $('fxno').textContent = note ? t(note) : ''; beatInfo(); for (const id in grads) gradient(id); }
// ---- Verläufe: 13 Farbreihen in 9 Mustern ----
function strip(cv, g) { const list = Gradients.bar(...g), n = Math.max(24, list.length); cv.width = n; cv.height = 1; const x = cv.getContext('2d'); for (let i = 0; i < n; i++) { x.fillStyle = PAL16[list[i % list.length]]; x.fillRect(i, 0, 1, 1); } }
function gradient(id) { const b = $(id); if (!b.firstChild) b.append(document.createElement('canvas')); strip(b.firstChild, grads[id]); b.setAttribute('aria-label', t('j_grad') + ': ' + t('gr_' + grads[id][0]) + ', ' + t('gp_' + grads[id][1])); }
function choose(id) { $('gpg').replaceChildren(...Gradients.PATTERNS.map(p => el('b', '', t('gp_' + p))), ...Gradients.RAMPS.flatMap(q => Gradients.PATTERNS.map(p => { const b = el('button'), cv = document.createElement('canvas'); b.title = t('gr_' + q) + ', ' + t('gp_' + p); b.setAttribute('aria-label', b.title); b.setAttribute('aria-pressed', q === grads[id][0] && p === grads[id][1]); strip(cv, [q, p]); b.append(cv); b.onclick = () => { grads[id] = [q, p]; $('gp').close(); gradient(id); if (/^[rsu]g$/.test(id)) fxChanged(); rebuild(); }; return b; }))); $('gp').showModal(); }
$('gp').querySelector('.x').onclick = () => $('gp').close(); $('gp').onclick = e => { if (e.target === $('gp')) $('gp').close(); };
// ---- Zeichensatz ----
function fontInfo() { $('chp').hidden = $('chx').hidden = !font; $('chn').textContent = font ? font.name : ''; if (!font) return; const g = $('chp').getContext('2d'); g.clearRect(0, 0, 160, 16); g.fillStyle = PAL16[1];
  [...'ABCDEFGHIJKLMNOPQRST', ...'UVWXYZ0123456789!?.,'].forEach((c, i) => { const h = font.chars[c.charCodeAt(0)] || Font8[c.charCodeAt(0)]; for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) if (parseInt(h.substr(y * 2, 2), 16) & 128 >> x) g.fillRect(i % 20 * 8 + x, (i / 20 | 0) * 8 + y, 1, 1); }); }
async function loadFont(f) { try { const b = await createImageBitmap(f), cv = document.createElement('canvas'); if (b.width > 4096 || b.height > 4096) throw Sid.fail('charset'); cv.width = b.width; cv.height = b.height; const g = cv.getContext('2d'); g.drawImage(b, 0, 0); font = { name: f.name.replace(/\.png$/i, '').slice(0, 80), chars: Charset.read(g.getImageData(0, 0, b.width, b.height).data, b.width, b.height) }; say('out', ''); fontInfo(); rebuild(); } catch (e) { oops('out', e && e.key ? e : Sid.fail('charset')); } }
$('chl').onclick = () => $('chf').click(); $('chf').onchange = e => { const f = e.target.files[0]; e.target.value = ''; if (f) loadFont(f); }; $('chx').onclick = () => { font = null; fontInfo(); rebuild(); };
// ---- Arbeitsdatei ----
const FIELDS = ['tt', 'bt', 'tw', 'ts', 'tm', 'tv', 'bs', 'bm', 'bv', 'hd', 'lv', 'ff', 'fo', 'mi', 'sc', 'hh', 'sz', 'up', 'sm', 'fa', 'th', 'bk', 'bp', 'g_organ', 'g_pulse', 'g_rainbow', 'rv', 'g_stripes', 'sv', 'sd', 'dbl', 'g_tunnel', 'ua', 'uv', 'ud', 'g_fly', 'fd', 'fp', 'fv', 'mo', 'fit'];
// Vorgaben für Dateien vor 1.1, dort gab es nur die Discokugel
const since11 = s => ({ ef: '', ez: '', sc: false, hh: false, dbl: '', g_tunnel: '', ua: true, uv: 4, ud: 'out', g_fly: s.g_ball ? 'ball' : '', fd: 'down', fp: 'right', fv: 4, ...s });
const project = () => Project.pack({ clips, order: order.map(o => [clips.findIndex(c => c.id === o.id), o.n, o.own ? { set: o.own.set, rg: o.own.rg, sg: o.own.sg, ug: o.own.ug, col: o.own.col } : null]), set: { ...Object.fromEntries([['d', pick()], ...FIELDS.map(i => [i, val(i)])]), ...(edit ? base.set : {}) }, colors: edit ? { ...colors, cols: base.col } : colors, grads: edit ? { ...grads, rg: base.rg, sg: base.sg, ug: base.ug } : grads, sexes, sid: sidRaw ? { name: sidName, bytes: sidRaw, song: +$('song').value } : null, font });
async function openProject(f) {
  let p; try { p = Project.unpack(await f.text()); } catch (e) { return oops('lmsg', e); } if (dirty && clips.length && !await (host.confirm || confirm)(t('j_replace'))) return;
  clips = p.clips.map(c => ({ id: ++uid, name: c.name, m: c.m })); order = p.order.slice(0, Core.MAXORDER).map(([c, n, own]) => ({ id: clips[c].id, n, raw: own })); edit = null; p.set = since11(p.set);
  for (const i of FIELDS) { const v = p.set[i], x = $(i); if (v === undefined) continue; if (x.type === 'checkbox') x.checked = !!v; else if (x.tagName === 'SELECT') { if ([...x.options].some(o => o.value === v)) x.value = v; } else x.value = String(v); }
  const d = [...document.querySelectorAll('[name=d]')].find(e => e.value === p.set.d); if (d) d.checked = true;
  for (const k in colors) if (p.colors[k] >= low(k) && p.colors[k] <= 15) setCol(k, p.colors[k] | 0);
  for (const k in grads) { const q = p.grads[k]; if (Array.isArray(q) && Gradients.RAMPS.includes(q[0]) && Gradients.PATTERNS.includes(q[1])) grads[k] = [q[0], q[1]]; } p.sexes.slice(0, 3).forEach((s, i) => { if (s === 'm' || s === 'w') sexes[i] = s; });
  // eigene Effekte: durch die Felder schicken, damit nur gültige Werte ankommen
  mode(); base = grab(); for (const o of order) { const w = o.raw; delete o.raw; if (!w) continue; const good = q => Array.isArray(q) && Gradients.RAMPS.includes(q[0]) && Gradients.PATTERNS.includes(q[1]); showFx({ set: since11(w.set && typeof w.set === 'object' ? w.set : {}), rg: good(w.rg) ? w.rg : base.rg, sg: good(w.sg) ? w.sg : base.sg, ug: good(w.ug) ? w.ug : base.ug, col: w.col >= 0 && w.col <= 15 ? w.col | 0 : base.col }); for (const i of FXF) if ($(i).tagName === 'SELECT' && $(i).selectedIndex < 0) $(i).value = base.set[i]; o.own = grab(); showFx(base); }
  font = p.font && Charset.clean(p.font.chars) ? { name: p.font.name, chars: Charset.clean(p.font.chars) } : null; clock = 0; fontInfo(); lists(); morphInfo(); if (p.sid) await loadSid({ name: p.sid.name, arrayBuffer: async () => p.sid.bytes }, p.sid.song); else noSid(); rebuild(); dirty = false; projName = f.name.replace(/\.mocapjoin$/i, ''); say('lmsg', 'j_opened', { f: f.name });
}
let projName = '';
$('popen').onclick = () => $('pf').click(); $('pf').onchange = e => { const f = e.target.files[0]; e.target.value = ''; if (f) openProject(f); };
$('psave').onclick = async () => { try { const p = await host.save((projName || fname()) + '.mocapjoin', project()); if (p) { projName = p.split(/[\\/]/).pop().replace(/\.mocapjoin$/i, ''); dirty = false; say('lmsg', 'saved', { p }); } } catch (e) { say('lmsg', 'saveerr', { e: e.message }, true); } };
// ---- Übergänge und Takt der Bewegung ----
function morphInfo() { $('mos').textContent = +$('mo').value ? de(+$('mo').value, 1) + ' s' : t('j_cut'); const f = enc && enc.join.scene.fit, r = enc && enc.join.rhythm; $('fiti').hidden = $('fit').value === 'off' || !clips.length; $('fiti').textContent = f && r ? t('j_fit_v', { b: de(60 * Core.PAL / f.P, 0), r: r.map(q => used[q.clip] ? used[q.clip].name + ' ' + (q.beats ? Math.round(100 / q.rate) + ' %' : t('j_free')) : '').join(', ') }) : t('j_fit_no'); }
$('mo').oninput = morphInfo; $('mo').onchange = () => { morphInfo(); rebuild(); };
function beatInfo() { morphInfo();  const m = $('bk').value === 'music', b = sid && sid.beat, s = enc && enc.join.scene; $('bpl').hidden = m && !!b; $('beati').textContent = m ? b ? (s && s.live ? t('j_beat_v3') : t('j_beat_bpm', { n: de(b.bpm, 0) })) + (s && s.all & 1 ? ' ' + t(s.voices ? 'j_voices' : 'j_voices_no') : '') : t('j_beat_no', { n: $('bp').value }) : t('j_beat_n', { n: $('bp').value }); }
const fx = k => ({ mode: $(k + 'm').value, speed: +$(k + 'v').value, ramp: grads[k + 'g'][0], pattern: grads[k + 'g'][1] }), part = (id, v, g) => $(id).checked && { speed: +$(v).value, ramp: grads[g][0], pattern: grads[g][1] };
const back = () => { const tun = $('g_tunnel').value, fly = $('g_fly').value, on = i => $(i).checked && !$(i).disabled; return { organ: on('g_organ'), pulse: on('g_pulse'), rainbow: on('g_rainbow') && part('g_rainbow', 'rv', 'rg'), stripes: on('g_stripes') && { ...part('g_stripes', 'sv', 'sg'), dir: $('sd').value },
  tunnel: tun ? { kind: tun, speed: +$('uv').value, ramp: $('ua').checked ? 'all' : grads.ug[0], pattern: $('ua').checked ? 'dither4' : grads.ug[1], dir: $('ud').value } : false, fly: fly ? { kind: fly, dir: $('fd').value, spin: $('fp').value, speed: +$('fv').value } : false, dbl: np() > 1 ? '' : $('dbl').value, color: colors.cols, theme: $('th').value, figure: $('ef').value, lines: $('ez').value }; };
// ---- Effekte je Eintrag: Der Kasten zeigt entweder die des ganzen Ablaufs (base) oder die eigenen eines Eintrags (order[i].own) ----
const FXF = ['ef', 'ez', 'g_organ', 'g_pulse', 'g_rainbow', 'rv', 'g_stripes', 'sv', 'sd', 'th', 'dbl', 'g_tunnel', 'ua', 'uv', 'ud', 'g_fly', 'fd', 'fp', 'fv'], val = i => $(i).type === 'checkbox' ? $(i).checked : $(i).value;
const grab = () => ({ set: Object.fromEntries(FXF.map(i => [i, val(i)])), rg: grads.rg.slice(), sg: grads.sg.slice(), ug: grads.ug.slice(), col: colors.cols, bg: back() });
let base = null, edit = null; // edit: Eintrag, dessen Effekte gerade im Kasten stehen, null = ganzer Ablauf
function showFx(f) { for (const i of FXF) if (f.set[i] !== undefined) { if ($(i).type === 'checkbox') $(i).checked = !!f.set[i]; else $(i).value = String(f.set[i]); } grads.rg = f.rg.slice(); grads.sg = f.sg.slice(); grads.ug = f.ug.slice(); setCol('cols', f.col); mode(); }
function forWhom(o) { if (!edit) base = grab(); edit = o; paled = null; showFx(o && o.own || base); fxList(); }
function fxChanged() { if (edit) edit.own = grab(); else base = grab(); fxList(); marks(); }
function fxList() { if (edit && !order.includes(edit)) { edit = null; showFx(base); } $('fxe').replaceChildren(new Option(t('j_forall'), ''), ...order.map((o, i) => new Option(i + 1 + '. ' + clip(o.id).name + (o.own ? ' ★' : ''), i))); $('fxe').value = edit ? order.indexOf(edit) : ''; $('fxe').disabled = !order.length; $('fxx').hidden = !(edit && edit.own); }
function marks() { const L = looks(); [...$('order').children].forEach((l, i) => { const w = order[i].own; l.querySelector('.fxm').hidden = !w; l.querySelector('.fig').textContent = w && w.set.ef ? L[w.set.ef] : ''; }); }
$('fxe').onchange = () => { const v = $('fxe').value; forWhom(v === '' ? null : order[+v]); if (v !== '') jump(+v); }; $('fxx').onclick = () => { if (edit) { edit.own = null; showFx(base); fxList(); marks(); rebuild(); } };
const opts = () => ({ kind: kind(), plus: pick() === 'bonesp', np: np(), sexes: sexes.slice(), sex: sexes[0], fast: { box: 2, mini: 3, shadow: 5 }[pick()] || +$('fa').value, low: $('hh').checked, theme: (edit ? base.set.th : $('th').value), color: edit ? base.col : colors.cols, bigHead: $('hd').value === '1', level: $('lv').checked, flat: $('ff').checked, follow: $('fo').checked, mirror: $('mi').checked, scan: $('sc').checked, size: +$('sz').value, up: +$('up').value, smooth: +$('sm').value });
for (const e of document.querySelectorAll('[name=d]')) e.onchange = () => { mode(); rebuild(); };
for (const i of ['sm', 'sz', 'up', 'fo', 'mi', 'sc', 'hh', 'lv', 'ff', 'fa', 'ts', 'bs', 'tv', 'bv', 'fit']) $(i).onchange = () => rebuild();
// Vor dem Farbtunnel tanzt die Figur schwarz, beim Ausschalten kommt die alte Farbe wieder
let paled = null; const pale = () => { const on = $('g_tunnel').value === 'tunnel'; if (on && !paled) { paled = [colors.cols, $('th').value]; setCol('cols', 0); $('th').value = 'schwarz'; } else if (!on && paled) { if (colors.cols === 0) setCol('cols', paled[0]); if ($('th').value === 'schwarz') $('th').value = paled[1]; paled = null; } };
for (const i of FXF) $(i).onchange = () => { if (i === 'g_tunnel') pale(); mode(); fxChanged(); rebuild(); };
for (const i of ['hd', 'tw', 'tm', 'bm', 'bk', 'bp']) $(i).onchange = () => { mode(); rebuild(); }; $('bp').oninput = beatInfo;
// Großschrift und AE OE UE SS schon beim Tippen, der Schreibzeiger bleibt an seiner Stelle
for (const i of ['tt', 'bt']) $(i).oninput = e => { const x = $(i); if (e && e.isComposing) return; const at = x.selectionStart, lead = x.value.slice(0, at), v = Core.plain(x.value).slice(0, x.maxLength > 0 ? x.maxLength : 3900); if (v !== x.value) { x.value = v; const p = Math.min(v.length, Core.plain(lead).length); x.setSelectionRange(p, p); } rebuild(400); };
for (const i of ['tt', 'bt']) $(i).addEventListener('compositionend', () => $(i).oninput());

// ---- Hintergrundprozess ----
let worker = null, wid = 0, wait = {};
function ask(m, ms) { if (!worker) { worker = new Worker('worker.js'); worker.onmessage = e => { const q = wait[e.data.id]; delete wait[e.data.id]; if (q) { clearTimeout(q.dog); if (e.data.err) q.no(e.data.err); else q.ok(e.data); } }; worker.onerror = e => drop({ message: e.message || '?' }); }
  return new Promise((ok, no) => { const id = ++wid; wait[id] = { ok, no, dog: setTimeout(() => drop(Sid.fail('calcslow')), ms) }; worker.postMessage({ ...m, id }); }); }
function drop(err) { if (worker) worker.terminate(); worker = null; sent = ''; const w = wait; wait = {}; for (const k in w) { clearTimeout(w[k].dog); w[k].no(err); } }

// ---- Musik ----
let sid = null, sidRaw = null, sidErr = null, turn = 0, checking = false, ac = null, voice = null, began = 0, loading = null;
function sidInfo() { $('sidi').classList.toggle('err', !!sidErr); $('sidx').hidden = !sidRaw; $('sndl').hidden = !sid; $('sidb').textContent = t(sidRaw ? 'sidother' : 'sidload');
  if (sidErr) { $('sidi').textContent = sidErr.key ? t('e_' + sidErr.key, sidErr.vars) : sidErr.message; return; } if (!sid) { $('sidi').textContent = t(checking ? 'sidcheck' : 'nomusic'); return; }
  const m = enc && enc.music, h = Sid.hex, s = (sid.name || t('untitled')) + (sid.author ? ' – ' + sid.author : '') + ', ' + de(sid.image.length / 1024, 1) + ' KB'; $('sidi').textContent = m ? m.base === m.from ? t('sid_at', { s, a: h(m.base) }) : t('sid_moved', { s, a: h(m.from), b: h(m.base) }) : t(sid.marks ? 'sid_can' : 'sid_fix', { s, a: h(sid.base) }); }
async function checkSid(song) { const me = ++turn; quiet(); sid = null; sidErr = null; checking = true; sidInfo(); buttons(); let s = null, err = null; try { s = (await ask({ job: 'sid', bytes: sidRaw, song, beat: true }, 90000)).sid; } catch (e) { err = e; } if (me !== turn) return; checking = false; sid = s; sidErr = err; sidInfo(); rebuild(); music(); }
let sidName = '';
async function loadSid(f, song) { try { const raw = new Uint8Array(await f.arrayBuffer()), p = Sid.parse(raw); sidRaw = raw; sidName = f.name || ''; $('song').replaceChildren(...Array.from({ length: p.songs }, (_, i) => new Option(i + 1, i + 1))); $('song').value = Math.min(p.songs, song || p.start); $('songl').hidden = p.songs < 2; await checkSid(+$('song').value); } catch (e) { noSid(e); } }
function noSid(err) { turn++; checking = false; quiet(); sid = sidRaw = null; sidErr = err || null; $('songl').hidden = true; sidInfo(); rebuild(); }
$('sidb').onclick = () => $('sf').click(); $('sf').onchange = e => { const f = e.target.files[0]; e.target.value = ''; if (f) loadSid(f); }; $('song').onchange = () => checkSid(+$('song').value); $('sidx').onclick = () => noSid();
function quiet() { if (voice) try { voice.stop(); } catch { /* schon aus */ } voice = null; }
// Musik zur Vorschau: läuft neben der Figur einfach weiter, wie auf dem C64
async function music() { if (!sid || !$('snd').checked || !playing) return quiet(); if (voice || loading === sid) return; const s = loading = sid;
  try { if (!s.pcm) s.pcm = (await ask({ job: 'listen', sid: { ...s, pcm: undefined }, seconds: 120, rate: 44100 }, 90000)).pcm; if (loading !== s) return; loading = null; if (s !== sid || !$('snd').checked || !playing || voice) return;
    ac = ac || new AudioContext(); await ac.resume(); const b = ac.createBuffer(1, s.pcm.length, 44100); b.copyToChannel(s.pcm, 0); voice = ac.createBufferSource(); voice.buffer = b; voice.loop = true; voice.connect(ac.destination); voice.start(); began = ac.currentTime; } catch (e) { if (loading === s) loading = null; $('snd').checked = false; oops('out', e); } }
$('snd').onchange = music;

// ---- Umrechnung ----
let timer = 0, version = 0, running = false, sent = '';
function rebuild(ms = 80) { clearTimeout(timer); version++; dirty = true; timer = setTimeout(convert, ms); buttons(); }
async function convert() {
  if (running) return; running = true;
  for (;;) { const v = version; used = clips.filter(c => order.some(o => o.id === c.id));
    if (!used.length) { enc = sim = null; say('out', ''); beatInfo(); }
    else { calc = true; buttons(); say('out', 'calc'); const o = opts(), sections = [], sig = JSON.stringify([used.map(c => c.id)]);
      used.forEach((c, k) => c.m.sections.forEach(s => sections.push({ start: s.start, end: s.end, aspect: c.m.aspect, part: c.m.part, clip: k })));
      Object.assign(o, { sections, aspect: 1, sid: sid ? { ...sid, pcm: undefined } : null, join: { n: used.length, morph: +$('mo').value, fit: $('fit').value, font: font && font.chars, order: order.map(q => [used.findIndex(c => c.id === q.id), q.n, q.own ? q.own.bg : null]), top: { text: $('tt').value, color: colors.tc, wide: $('tw').checked, speed: +$('ts').value, fx: fx('t') }, bottom: { text: $('bt').value, color: colors.bc, speed: +$('bs').value, fx: fx('b') }, bg: { ...(edit ? base : grab()).bg, beat: $('bk').value, bpm: +$('bp').value } } });
      Object.assign(o, Core.settle(o)); o.tpl = tpl[Core.tplName(o.kind, o.np, o.join)].length; const S = sig === sent ? null : used.flatMap(c => c.m.sections).flatMap((s, sec) => s.people.flatMap((P, per) => P.map(q => ({ ...q, sec, per })))); sent = sig;
      try { const r = await ask({ job: 'convert', o, S }, 120000); if (v === version) { const f = place(); enc = r.enc; sim = new Core.Sim(enc); const n = stage ? stage.n : 0; stage = new Core.Stage(enc); stage.n = n; clock = f(); beatInfo(); $('total').textContent = '– ' + short(enc.join.ticks / Core.PAL); say('out', ''); } }
      catch (e) { if (v === version) { enc = sim = null; if (e && e.key === 'shortclip') e.vars = { n: used[e.vars.n - 1].name }; oops('out', e); } } }
    if (v === version) break; }
  running = calc = false; info(); buttons(); sidInfo();
}
// Beim Umrechnen an derselben Stelle weiterspielen
function place() { const f = enc && enc.join.ticks ? (clock % enc.join.ticks) / enc.join.ticks : 0; return () => Math.floor(f * enc.join.ticks); }
function buttons() { $('psave').disabled = !clips.length; const off = !enc || calc || checking || running; for (const i of ['prg', 'asm']) $(i).disabled = off; $('play').disabled = $('pos').disabled = !sim; $('empty').hidden = !!enc; }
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
let stage = null, playing = true, clock = 0, frame = 0, lastT = 0, held = false;
function jump(i) { const q = sim && enc.join.plan.find(p => p.n === i); if (q) { clock = q.at; lock(true); } }
$('play').onclick = () => { playing = !playing; $('play').textContent = playing ? '❚❚' : '▶'; music(); };
$('pos').oninput = () => { if (sim) clock = +$('pos').value * (enc.join.ticks - 1); }; $('pos').onpointerdown = () => { held = true; }; addEventListener('pointerup', () => { held = false; });
// Schlag der dritten Stimme: mit Ton genau zur Musik, sonst nach der Uhr der Vorschau
let shown = 0; const hit = k => { const b = sid && sid.beat; if (!b) return false; const f = Math.floor(heard()); return b.v3[(f - k + 1 + b.v3.length) % b.v3.length]; };
// Bild der Musik: mit Ton der wirklich gespielte Ton, sonst die Uhr der Vorschau
const heard = () => voice ? (ac.currentTime - began) % voice.buffer.duration * Core.PAL : frame;
// Mit Takt: Figur und Musik laufen gemeinsam, auch nach einem Sprung im Ablauf. now: sofort, sonst sanft
function lock(now) { const f = enc && enc.join.scene.fit; if (!f || !playing) return; let d = (heard() - enc.join.wait - clock) % f.P; if (d > f.P / 2) d -= f.P; if (d < -f.P / 2) d += f.P; clock += now ? d : d * .12; if (clock < 0) clock += enc.join.ticks; }
function tick(now) {
  requestAnimationFrame(tick); const dt = Math.min(200, now - lastT) / 1000 * Core.PAL; lastT = now; if (playing && !held) { clock += dt; frame += dt; lock(); }
  id.data.fill(0); for (let i = 3; i < id.data.length; i += 4) id.data[i] = 255; const put = (x, y, c) => { const q = ((y + 12) * 352 + x + 16) * 4, k = RGB[c]; id.data[q] = k[0]; id.data[q+1] = k[1]; id.data[q+2] = k[2]; };
  if (sim) { const T = enc.join.ticks; clock %= T; sim.draw(buf, clock); for (let k = Math.min(20, Math.floor(frame) - shown); k > 0; k--) { const s = enc.join.scene; if (!s.tk) stage.tk = (s.ph + s.inc * Math.max(0, Math.floor(heard()) - k)) % 65536; const f = Math.floor(heard()) - k + 1, L = sid && sid.beat && sid.beat.lv, N = L ? L.length / 3 : 1, q = ((f % N) + N) % N; stage.step(hit(k), L ? [L[q*3], L[q*3+1], L[q*3+2]] : null, sim.entry(clock).n); } shown = Math.floor(frame); stage.paint(buf, put);
    if (!held) $('pos').value = clock / T; $('time').textContent = short(clock / Core.PAL) + ' / ' + short(T / Core.PAL); const a = sim.entry(clock); [...$('order').children].forEach((l, i) => l.classList.toggle('now', i === a.n)); }
  else $('time').textContent = '';
  cg.putImageData(id, 0, 0);
}

// ---- Sprache und Tag/Nacht kommen vom Hauptfenster ----
function applyLang() {
  t = I18N.make(lang); document.documentElement.lang = lang; document.documentElement.dataset.theme = conf.theme;
  for (const e of document.querySelectorAll('[data-i]')) e.textContent = t(e.dataset.i); for (const e of document.querySelectorAll('[data-t]')) e.title = t(e.dataset.t); for (const e of document.querySelectorAll('[data-a]')) e.setAttribute('aria-label', t(e.dataset.a)); for (const e of document.querySelectorAll('[data-p]')) e.placeholder = t(e.dataset.p);
  for (const o of $('th').options) o.textContent = t('th_' + o.value); for (const o of $('fd').options) o.textContent = t('way_' + o.value); for (const q in colors) [...$(q).children].forEach((b, i) => { b.title = t('c' + (i + low(q))); b.setAttribute('aria-label', b.title); });
  if (!ready) return; for (const k in said) say(k, ...said[k]); lists(); morphInfo(); info(); sidInfo(); buttons();
}
host.onConf(c => { conf.theme = c.theme; lang = conf.lang = c.lang; applyLang(); });
