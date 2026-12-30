// C64-MOCAP Kern: Landmarken -> 17 Gelenke -> C64-Daten. Läuft im Browser und in Node.
(function (root) {
'use strict';
const Poly = root.Poly || require('./poly.js'), Sid = root.Sid || require('./sid.js'), Font8 = root.Font8 || require('./font.js'), Gradients = root.Gradients || require('./gradients.js'), Objects = root.Objects || require('./objects.js'), Rhythm = root.Rhythm || (typeof require === 'function' ? require('./rhythm.js') : null);
const PAL = 50.1246;
const JOINTS = ['head','thorax','lclavicle','rclavicle','lhumerus','rhumerus','lhand','rhand','root',
  'lhipjoint','rhipjoint','lfemur','rfemur','ltibia','rtibia','lfoot','rfoot'];
const BONES = [[0,1],[1,2],[1,3],[2,4],[3,5],[4,6],[5,7],[1,8],[8,9],[8,10],[9,11],[10,12],[11,13],[12,14],[13,15],[14,16]];
const PLUS = BONES.map((b, i) => i === 7 ? [2,9] : i === 8 ? [3,10] : i === 9 ? [9,10] : b); // Bones+: Schultern direkt an der Hüfte, ohne Beckenmitte
const NJ = 17;
const XMIN = 4, XMAX = 242, YMIN = 4, YMAX = 187;

// 33 MediaPipe-Punkte (x,y,z je Punkt) -> 17 Gelenke wie im Bones-Schema
// neck: wie weit der Punkt zwischen den Schultern Richtung Kopf sitzt (nur für die Bones-Figur, das Körpermodell braucht ihn tiefer)
function toJoints(p, d, neck) {
  const g = (i, k) => p[i * d + k], out = new Float64Array(NJ * d);
  for (let k = 0; k < d; k++) {
    const sh = (g(11,k) + g(12,k)) / 2, hp = (g(23,k) + g(24,k)) / 2, sp = sh - hp;
    const ear = (g(7,k) + g(8,k)) / 2;
    const v = [ear + (ear - sh) * 0.25, neck ? sh + (ear - sh) * neck : sh - sp * 0.06, g(11,k) + sp * 0.05, g(12,k) + sp * 0.05,
      g(13,k), g(14,k), g(15,k), g(16,k), hp + sp * 0.17, g(23,k), g(24,k), g(25,k), g(26,k),
      g(27,k), g(28,k), g(31,k), g(32,k)];
    for (let j = 0; j < NJ; j++) out[j * d + k] = v[j];
  }
  return out;
}
const headAxes = w => { const e = k => (w[21+k] + w[24+k]) / 2; return [0,1,2].map(k => w[21+k] - w[24+k]).concat([0,1,2].map(k => w[k] - e(k)), Array.from(w.slice(87, 93))); }; // dazu die Fersen
const BIG = 340; // größter Maßstab, wenn überall nur ein Teil des Körpers zu sehen ist
const VIS = [[7,8],[11,12],[11],[12],[13],[14],[15],[16],[23,24],[23],[24],[25],[26],[27],[28],[31],[32]];
const pct = (a, q) => { const b = Float64Array.from(a).sort(); return b[Math.max(0, Math.min(b.length - 1, Math.round(q * (b.length - 1))))]; };

// samples: [{t, lm:[33*4: x,y,z,vis] , w:[33*3]}] nur erkannte Bilder, x/y 0..1
function analyse(samples, aspect) {
  const S = samples.filter(s => s.lm).map(s => {
    const xy = new Float64Array(66), vis = new Float64Array(NJ);
    for (let i = 0; i < 33; i++) { xy[i*2] = s.lm[i*4] * aspect; xy[i*2+1] = s.lm[i*4+1]; }
    VIS.forEach((l, j) => vis[j] = Math.max(0.05, l.reduce((a, i) => a + s.lm[i*4+3], 0) / l.length));
    // Maßstab: Bildhöhe je Meter, kleinste Quadrate gegen das Weltmodell
    let mx=0,my=0,wx=0,wy=0; const idx=[11,12,13,14,15,16,23,24,25,26,27,28];
    for (const i of idx) { mx+=xy[i*2]; my+=xy[i*2+1]; wx+=s.w[i*3]; wy+=s.w[i*3+1]; }
    const n=idx.length; mx/=n;my/=n;wx/=n;wy/=n; let a=0,b=0;
    for (const i of idx) { const ux=s.w[i*3]-wx, uy=s.w[i*3+1]-wy; a+=ux*(xy[i*2]-mx)+uy*(xy[i*2+1]-my); b+=ux*ux+uy*uy; }
    const b2 = toJoints(xy, 2, .2), j2 = new Float64Array(38), b3 = toJoints(s.w, 3), j3 = new Float64Array(63); j2.set(b2); j2.set(xy.slice(58, 62), 34); j3.set(b3); j3.set(headAxes(s.w), 51);
    j2.ear = [(xy[14] + xy[16]) / 2, (xy[15] + xy[17]) / 2];
    return { t: s.t, j2, j3, vis, s: Math.max(0.05, a / (b || 1)) };
  });
  // Abschnitte: Schnitt/Personenwechsel nicht verschmieren
  let seg = 0;
  S.forEach((s, i) => {
    if (i) { const p = S[i-1], dt = s.t - p.t;
      const d = Math.hypot(s.j2[16]-p.j2[16], s.j2[17]-p.j2[17]) / p.s;
      if (dt > 0.6 || d > 0.35 + 1.5 * dt || Math.abs(Math.log(s.s / p.s)) > 0.5) seg++; }
    s.seg = seg;
  });
  // kurze Abschnitte (Fehlerkennungen) verwerfen
  const cntSeg = {}; S.forEach(s => cntSeg[s.seg] = (cntSeg[s.seg] || 0) + 1);
  const keep = S.filter(s => cntSeg[s.seg] >= Math.min(6, S.length));
  return keep.length ? keep : S;
}

function median3(S, key, n) {
  const orig = S.map(s => s[key]);
  return S.map((s, i) => {
    if (!i || i === S.length - 1 || S[i-1].seg !== s.seg || S[i+1].seg !== s.seg) return orig[i];
    const o = new Float64Array(n);
    for (let k = 0; k < n; k++) { const a = orig[i-1][k], b = orig[i][k], c = orig[i+1][k]; o[k] = Math.max(Math.min(a,b), Math.min(Math.max(a,b), c)); }
    return o;
  });
}

// Gauß-Glättung + Abtastung zu Zeiten T. get(i,k) -> Wert, wt(i,k) -> Gewicht
function resample(S, T, n, sigma, get, wt) {
  const out = []; let lo = 0;
  for (const t of T) {
    let c = lo; while (c + 1 < S.length && Math.abs(S[c+1].t - t) <= Math.abs(S[c].t - t)) c++;
    lo = c; const seg = S[c].seg, r = new Float64Array(n), w = new Float64Array(n), R = sigma * 3 + 1e-6;
    // Lücke im selben Abschnitt: linear überbrücken
    const a = S[c].t <= t ? c : c - 1, b = a + 1;
    let any = false;
    for (let dir = -1; dir <= 1; dir += 2)
      for (let i = dir < 0 ? c : c + 1; i >= 0 && i < S.length && S[i].seg === seg && Math.abs(S[i].t - t) <= Math.max(R, Math.abs(S[c].t - t)); i += dir) {
        const g = Math.exp(-0.5 * ((S[i].t - t) / sigma) ** 2) + 1e-9; any = true;
        for (let k = 0; k < n; k++) { const q = g * wt(i, k); r[k] += q * get(i, k); w[k] += q; }
      }
    if (a >= 0 && b < S.length && S[a].seg === seg && S[b].seg === seg && S[b].t - S[a].t > 2.5 * sigma) {
      const f = (t - S[a].t) / (S[b].t - S[a].t);
      for (let k = 0; k < n; k++) r[k] = get(a, k) * (1 - f) + get(b, k) * f;
    } else for (let k = 0; k < n; k++) r[k] /= w[k];
    out.push(r);
  }
  return out;
}

// Arten: 'bones' (2D-Punkte) und 'poly' (Low Poly). FB = Bytes je Schritt
// Eine Person: eigener schneller Player. Mehrere (np 2-3): Player mit Personenschleife
const KIND = { bones: { nc: 34, fb: 17, fix: 216, end: 0xcbc0 }, poly: { nc: 40, fb: 23, fix: 1200, end: 0xc800 } }, MULTI = { bones: { nc: 34, fb: 17, fix: 224, end: 0xc500 }, poly: { nc: 40, fb: 23, fix: 400, mod: 840, end: 0xc700 } };
const layout = (kind, np = 1) => { const k = (np > 1 ? MULTI : KIND)[kind], mod = (k.mod || 0) * np; return { nc: k.nc * np, fb: k.fb * np, fix: k.fix + mod, base: k.fix, end: k.end, nc1: k.nc, fb1: k.fb }; };
const tplName = (kind, np = 1, join = null) => (np > 1 ? kind + 'n' : kind) + (join ? 'j' : '') + (join && join.mix ? 'x' : '');
const EXT = 568; // Angaben zu Musik und Packung am Ende des Players, direkt vor cfg
const org = tplLen => tplLen - 2 + 0x0801;
// ---------- Figur je Eintrag ----------
// Stil in einem Byte wie im Player: Bits 0-2 Figur, Bit 3 jede zweite Zeile frei, Bit 4 halbe Höhe. join.bg: { figure: Schlüssel aus FIG, lines: Schlüssel aus LINES }, leer = wie o
const FIG = { bones: 6, bonesp: 7, poly: 0, simple: 1, box: 2, mini: 3, shadow: 5 }, LINES = { full: 0, scan: 1, half: 2, both: 3 };
const family = st => (st & 7) > 5 ? -1 : (st & 7) === 5 ? 2 : (st & 7) > 1 ? 1 : 0, FAMFAST = [0, 2, 5]; // Modelle: fein, Vierkant, Schatten; Strichmännchen brauchen keins
const styleOf = (b, o) => { const d = o.def ?? ((o.kind === 'bones' ? o.plus ? 7 : 6 : +o.fast || 0) | (o.scan ? 8 : 0) | (o.low ? 16 : 0)), f = b && b.figure in FIG ? FIG[b.figure] : d & 7, l = b && b.lines in LINES ? LINES[b.lines] : d >> 3; return f | (f > 5 ? l & 1 : l) << 3; };
const styles = o => o.join ? (o.join.order || [[0, 1]]).slice(0, MAXORDER).map(q => styleOf(q[2] || o.join.bg, o)) : [styleOf(null, o)];
const families = o => { const F = o.kind === 'poly' ? [...new Set(styles(o).map(family))].filter(f => f >= 0).sort() : []; return F.length || o.kind !== 'poly' ? F : [1]; };
// Welcher Player passt zum Ablauf? Nur Strichmännchen einer Art: Bones-Player. Sonst der Low-Poly-Player, gemischt mit eingebauten Strichmännchen (mix)
function settle(o) { if (!o.join) return o; const def = styleOf(null, o), S = styles({ ...o, def }), one = new Set(S).size === 1, bones = S.some(v => (v & 7) > 5), kind = bones && one ? 'bones' : 'poly', f = S[0];
  return { ...o, def, kind, plus: kind === 'bones' && (f & 7) === 7, fast: kind === 'poly' ? f & 7 : 0, scan: !!(f & 8), low: !!(f & 16), join: { ...o.join, mix: bones && !one } }; }
// ---------- Join: Ablaufliste und Texte ----------
// o.join: { order: [[Bewegung, Wiederholungen], ...], n: Anzahl Bewegungen, top: { text, color, wide, speed }, bottom: { text, color, speed } }
const JEXT = 650, JO = { top: 17, sw: 41, ord: 291, rep: 355, plo: 419, phi: 443, slo: 467, shi: 491, klo: 515, khi: 539 }, MAXCLIPS = 24, MAXORDER = 64;
const SWING = [0, 250, 200, 150, 110, 80]; // Bilder für einen Weg des oberen Texts
const FLOOR = 21, ROOF = 8;                 // Platz für die Texte: Zeilen unten und oben im Figurfenster
const LIKE = { '„': '"', '“': '"', '”': '"', '‘': "'", '’': "'", '‚': ',', '–': '-', '—': '-', '…': '...', '€': 'EUR', '\t': ' ', '\n': ' ' };
// Nur Großschrift: Umlaute werden AE OE UE, ß wird SS, andere Akzente fallen weg
const plain = s => [...String(s || '')].map(c => LIKE[c] || c).join('').replace(/ä/gi, 'AE').replace(/ö/gi, 'OE').replace(/ü/gi, 'UE').replace(/ß|ẞ/g, 'SS').replace(/æ/gi, 'AE').replace(/œ/gi, 'OE').replace(/ø/gi, 'O').replace(/å/gi, 'A').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toUpperCase().replace(/[^]/gu, c => c >= ' ' && c <= '~' ? c : '?');
// So viele Zeichen passen oben: 3 je Sprite, große Bones-Köpfe brauchen eigene Sprites, laufende Farben je ein Leerzeichen Rand
const topFit = (first, wide, run) => Math.min(wide ? 15 : 20, 3 * (8 - first) - (run ? 2 : 0));
const topMax = (kind, np, bigHead, wide, run) => topFit(kind === 'bones' && bigHead ? np : 0, wide, run);
// ---------- Farbeffekte und Hintergrund ----------
// Text: fx: { mode: 'solid' | 'blink' | 'pulse' | 'run', speed: 1-8, ramp, pattern }
// join.bg: { organ, pulse, fly: { kind, dir, spin, speed }, rainbow: { speed, ramp, pattern }, stripes: { speed, ramp, pattern, dir }, tunnel: { kind: 'tunnel' | 'moire', speed, ramp, pattern, dir }, dbl, color, theme, beat: 'music' | 'fixed', bpm }
// stripes.dir: 'up' | 'down' | 'out' (von der Mitte nach außen) | 'in' (von außen in die Mitte), nur eine Hälfte: 'cdown' | 'cup' (untere), 'ctop' | 'topc' (obere)
// fly.kind, fly.dir: siehe objects.js. tunnel.dir: 'out' | 'in', tunnel.ramp auch 'all' = alle Verläufe nacheinander. color, theme: Farbe der Figur in diesem Eintrag
// join.morph: Dauer der Übergänge in Sekunden, 0 = harter Schnitt; join.fit: 'off' | 'auto' | 'fast' | 'slow'; join.font: { Zeichencode: 16 Hexziffern }
const STEP = [0, 14, 22, 34, 50, 72, 105, 160, 255], BLINK = [0, 50, 38, 29, 22, 18, 15, 12, 10], MODE = { solid: 0, blink: 1, pulse: 1, run: 2 };
const FX = { organ: 1, pulse: 2, fly: 4, rainbow: 8, stripes: 16, tunnel: 32 }, MOODS = [[11, 15, 1], [6, 14, 3], [9, 8, 7], [2, 10, 7], [11, 5, 7], [4, 14, 1], [6, 4, 3]], MOODBEATS = [0, 16, 8, 6, 4, 3, 2, 2, 1];
const BRIGHT = { 2: 10, 4: 14, 5: 13, 6: 14, 8: 7, 9: 10, 11: 15, 12: 15 }; // vor farbigem Hintergrund bleibt die Figur hell und damit sichtbar
const PULSE = [4,4,6,0, 2,2,9,0, 6,6,6,0, 5,11,11,0, 8,9,9,0, 12,11,11,0], LED = l => l < 12 ? 5 : l < 17 ? 7 : 2;
const HALF = [4, 3, 2, 1, 0, 0, 1, 2, 3, 4], FLOW = { up: f => f, down: f => 9 - f, in: f => HALF[f], out: f => 4 - HALF[f], cdown: f => f < 5 ? 255 : 9 - f, cup: f => f < 5 ? 255 : f - 5, ctop: f => f > 4 ? 255 : f, topc: f => f > 4 ? 255 : 4 - f }; // Farbe je Streifen, von oben gezählt
// Anteil am Restweg je verbleibendem Schritt des Übergangs, wie im Player
const GLIDE = Array.from({ length: 64 }, (_, n) => n ? Math.min(255, Math.floor(256 * 1.7 / (n + .7) + .5)) : 0);
const wrap = (a, n) => a.concat(Array.from({ length: n }, (_, i) => a[i % a.length]));
// gemessen in VICE: was Texte und Effekte an Tempo kosten
const sceneCost = j => (j.texts.any ? .86 : .93) * [1, 2, 4, 8, 16, 32].reduce((a, f, i) => a * (1 - (1 - [.93, .98, .91, .93, .9, .91][i]) * j.scene.map.filter(q => j.scene.list[q].fl & f).length / j.scene.map.length), 1) * j.scene.map.reduce((a, q) => { const l = j.scene.list[q]; return a + (l.moire ? .55 : 1) * (l.plan && l.plan[0] ? .8 : 1); }, 0) / j.scene.map.length * (j.texts.top && j.texts.tf.m === 2 ? .97 : 1) * (j.texts.low && j.texts.bf.m === 2 ? .98 : 1);
function textFx(x, color) { const f = x && x.fx || {}, m = MODE[f.mode] || 0, s = Math.max(1, Math.min(8, f.speed || 4)); if (!m) return { m, inc: 0, n: 1, tab: [] };
  if (f.mode === 'blink') return { m, inc: Math.min(255, Math.round(256 / BLINK[s])), n: 2, tab: [color, 0] };
  let g = Gradients.bar(f.ramp, f.pattern); if (m === 2) g = g.map(c => c || g[0]); return { m, inc: STEP[s], n: g.length, tab: m === 2 ? wrap(g, 39) : g }; }
// Lichtpunkt und zwei Bilder der Discokugel als Sprites
const BALLS = (() => { const b = new Uint8Array(192), set = (k, x, y) => { b[k*64 + y*3 + (x >> 3)] |= 128 >> (x & 7); };
  for (let y = 0; y < 21; y++) for (let x = 0; x < 24; x++) { const d = Math.hypot(x - 11.5, (y - 10) * 1.02); if (d < 4 || d < 7.2 && (x + y) % 2 === 0 || d < 10 && x % 2 === 0 && (x / 2 + y) % 2 === 0) set(0, x, y); }
  for (const k of [1, 2]) for (let y = 0; y < 21; y++) for (let x = 0; x < 24; x++) { const dy = y - 11, w = Math.sqrt(Math.max(0, 81 - dy * dy)); if (y < 3 && (x === 11 || x === 12)) { set(k, x, y); continue; } if (Math.abs(dy) > 9 || Math.abs(x - 11.5) > w * 1.12) continue;
    const u = Math.asin(Math.max(-1, Math.min(1, (x - 11.5) / (w * 1.12 + .01)))) / Math.PI * 9 + (k - 1) * .5 + 9, a = Math.floor(u), c = Math.floor((dy + 9) / 3); if ((dy + 9) % 3 === 2) continue; if ((a * 7 + c * 5 + k * 3) % 4 !== 0 || Math.abs(x - 11.5) > w * 1.12 - 1.2) set(k, x, y); }
  return b; })();
function texts(j, first) {
  const tf = textFx(j.top, (j.top && j.top.color) || 1), bf = textFx(j.bottom, (j.bottom && j.bottom.color) || 1), run = tf.m === 2, top = plain(j.top && j.top.text).trim().slice(0, topFit(first, j.top && j.top.wide, run)), b = plain(j.bottom && j.bottom.text).trim(), chars = [' '], idx = s => Array.from(s, c => { let i = chars.indexOf(c); if (i < 0) { i = chars.length; chars.push(c); } return i; });
  let low = b; if (b) { low += '      '; while (low.length % 3) low += ' '; if (low.length > 4000) throw Sid.fail('textlong'); }
  const pad = top && run ? 1 : 0, ti = idx(' '.repeat(pad) + top), bi = idx(low), font = new Uint8Array(chars.length * 8); chars.forEach((c, i) => { const n = c.codePointAt(0), h = n > 32 && j.font && j.font[n] || Font8[n] || ''; for (let q = 0; q < 8; q++) font[i*8+q] = parseInt(h.substr(q * 2, 2) || '0', 16); });
  const wide = !!(top && j.top.wide), cw = wide ? 16 : 8, w = top.length * cw, N = SWING[(j.top && j.top.speed) || 3], sw = Array.from({ length: N }, (_, i) => Math.round((320 - w) * (1 - Math.cos(Math.PI * i / (N - 1))) / 2)), tn = top ? Math.ceil((top.length + 2 * pad) / 3) : 0;
  return { top, low, ti, bi, font, wide, sw, pad: pad * cw, tn, tf, bf, any: !!(top || low) };
}
// Eine Zusammenstellung von Effekten als Tabellen. b wie join.bg, all = alle Effekte, die irgendwo im Ablauf vorkommen
const PALE = { 8: 2, 9: 2, 10: 4, 11: 6, 12: 4, 13: 3, 14: 4, 15: 3 }; // Low Poly: Farb-RAM nur 0-7
const code = theme => { const t = Poly.THEMES[theme] || Poly.THEMES.grau, q = [0, 0, 0, 0]; t.code.forEach((c, i) => q[c] = t.c[i]); return [q[3] | 8, q[1], q[2]]; }; // Farb-RAM, $d022, $d023
const two = theme => Poly.THEMES[theme + '2'] ? theme + '2' : theme;
// Was sich nicht verträgt, fällt weg: Tunnel und Moiré brauchen Farb-RAM und Hintergrundfarbe für sich allein
const tidy = b => { const r = { ...b }; if (r.ball && !r.fly) r.fly = { kind: 'ball' }; delete r.ball; if (r.tunnel) for (const k of ['organ', 'pulse', 'rainbow', 'stripes']) delete r[k]; if (r.stripes) delete r.pulse; return r; };
function look(b, poly, own = {}) { b = tidy(b);
  const st = styleOf(b, own), knob = poly && (st & 7) > 5, mono = poly && (st & 7) > 4; // knob: Strichmännchen im Low-Poly-Player, mono: einfarbige Figur
  const fl = Object.keys(FX).reduce((a, k) => a | (b[k] ? FX[k] : 0), 0), sp = v => Math.max(1, Math.min(8, v || 4)), flow = Array.from({ length: 10 }, (_, f) => (FLOW[b.stripes && b.stripes.dir] || FLOW.up)(f)); let fig = [], fs = 1, grid = [], gs = 0;
  if (b.rainbow) { if (mono) { const g = Gradients.bar(b.rainbow.ramp, b.rainbow.pattern).filter(c => c).map(c => fl & 18 ? BRIGHT[c] ?? c : c); fig = g.filter((c, i) => c !== g[(i || g.length) - 1] || g.length === 1).slice(0, 40).flatMap(c => [c, c, knob ? c : c & 7 | 8]); if (!fig.length) fig = [1, 1, knob ? 1 : 9]; fs = MOODBEATS[sp(b.rainbow.speed)]; } else if (poly) { fig = MOODS.flatMap(m => [m[0], m[1], m[2] | 8]); fs = MOODBEATS[sp(b.rainbow.speed)]; } else { fig = Gradients.bar(b.rainbow.ramp, b.rainbow.pattern).filter(c => c).map(c => fl & 18 ? BRIGHT[c] ?? c : c); fs = Math.min(fig.length - 1, [0, 1, 1, 2, 2, 3, 4, 5, 6][sp(b.rainbow.speed)]); } }
  if (b.stripes) { grid = Gradients.bar(b.stripes.ramp, b.stripes.pattern); gs = STEP[sp(b.stripes.speed)]; }
  const moire = !!b.tunnel && b.tunnel.kind === 'moire'; let pace = null; if (b.tunnel) { const m = poly ? PALE : null; grid = b.tunnel.ramp === 'all' ? Gradients.RAMPS.flatMap(r => Gradients.bar(r, b.tunnel.pattern, m)) : Gradients.bar(b.tunnel.ramp, b.tunnel.pattern, m); if (poly && !knob) grid = grid.map(c => c | 8); pace = (moire ? Objects.MPACE : Objects.TPACE)[sp(b.tunnel.speed)]; }
  const theme = poly ? own.vari ? two(b.theme || own.first || own.theme) : b.theme || own.first || own.theme : null, ink = b.color ?? own.color ?? 1, col = b.rainbow && poly ? [fig[2], fig[0], fig[1]] : knob || !poly ? [ink, 0, 0] : mono ? [ink & 7 | 8, ink, ink] : code(theme); if (poly && !knob && fl & 32) col[0] &= 7;
  return { fl, st, knob, fig, fs, grid, gs, flow, dbl: DBL[b.dbl] || 0, col, theme, fly: b.fly ? { kind: Objects.KINDS.includes(b.fly.kind) ? b.fly.kind : 'ball', dir: b.fly.dir, spin: b.fly.spin, speed: b.fly.speed } : null, moire, pace, back: b.tunnel && (b.tunnel.dir === 'in') !== moire ? 1 : 0 };
}
// Alle Effekte des Ablaufs: list = verschiedene Zusammenstellungen, map = welche davon je Eintrag gilt. Eintrag [Bewegung, Anzahl, eigene Effekte?]
function scene(o) {
  const J = o.join || {}, b = J.bg || {}, poly = o.kind === 'poly', keys = [], list = [], map = (J.order || [[0, 1]]).slice(0, MAXORDER).map(q => { const l = look(q[2] || b, poly, o), k = JSON.stringify(l); let i = keys.indexOf(k); if (i < 0) { i = keys.length; keys.push(k); list.push(l); } return i; });
  const low = !!plain(J.bottom && J.bottom.text).trim(), top = !!plain(J.top && J.top.text).trim(), half = list.some(l => l.dbl); for (const l of list) l.plan = l.fly ? Objects.plan(l.fly, low) : null; for (const l of list) if (half && !l.dbl) l.dbl = 1;
  const all = list.reduce((a, l) => a | l.fl, 0), tube = all & 32 ? Objects.field(top, low) : null, first = heads(o), sm = all & 4 ? 255 & ~((1 << first) - 1) : 0;
  const beat = o.sid && o.sid.beat, music = b.beat !== 'fixed' && beat, live = music && beat.hits >= 40 && beat.hits <= 190, bpm = Math.max(30, Math.min(240, music ? beat.bpm : b.bpm || 120)), P = music && beat.P || 60 * PAL / bpm, on = J.fit && J.fit !== 'off' && (music || b.beat === 'fixed'), inc = Math.round(65536 * bpm / 60 / PAL);
  return { ...list[map[0]], poly, list, map, all, sm, first, low, tube, beatlen: music || on ? P : 0, tk: live ? 1 : 0, inc, ph: (65536 - ((music ? beat.phase : 0) * inc) % 65536) % 65536, bpm, fit: on ? { P, phase: music ? beat.phase : 0, pace: J.fit } : null, live: !!live, voices: !!(all & 1 && o.sid && o.sid.hooks) };
}
// Verläufe der Effekte, jeder nur einmal im Speicher
const sheet = l => l.grid.length ? wrap(l.grid, l.pace ? Objects.SPAN : 9) : [];
const sheets = S => { const m = new Map(); for (const l of S.list) for (const a of [l.fig, sheet(l)]) if (a.length) m.set(a.join(), a); return [...m.values()]; };
const runs = order => Math.min(255, order.slice(0, MAXORDER).reduce((a, q) => a + Math.max(1, Math.min(255, q[1] | 0)), 0)); // Länge der Tabelle der Übergänge
// ---------- Figur verdoppeln ----------
// o.dbl (Hauptprogramm) oder dbl in den Effekten (Join): 'plain' = zweimal gleich, 'mirror' = gespiegelt. Nur mit einer Person.
const DBL = { plain: 2, mirror: 3 }, HALFMIN = 12, HALFMAX = 123;
const dbls = o => (o.np || 1) > 1 ? [0] : o.join ? (o.join.order || [[0, 1]]).slice(0, MAXORDER).map(q => DBL[(q[2] || o.join.bg || {}).dbl] || 0) : [DBL[o.dbl] || 0];
const half = o => dbls(o).some(d => d), rev = o => dbls(o).includes(3) ? o.join && o.join.mix ? 512 : 256 : 0; // half: die Figur bleibt in der linken Hälfte des Puffers
const heads = o => o.kind === 'bones' && o.bigHead ? (o.np || 1) * (half(o) ? 2 : 1) : 0;
const REV = poly => Uint8Array.from({ length: 256 }, (_, v) => { let r = 0; if (poly) for (let i = 0; i < 4; i++) r |= (v >> i * 2 & 3) << 6 - i * 2; else for (let i = 0; i < 8; i++) r |= (v >> i & 1) << 7 - i; return r; });
// Bild der einen Figur (256x192) so anordnen, wie es die Zeichenmatrix auf dem C64 zeigt
function arrange(buf, mode) { if (!mode) return; const s = buf.slice(); buf.fill(0); for (let y = 0; y < 192; y++) for (let x = 8; x < 128; x++) { const c = s[y*256 + x]; if (!c) continue; const q = y * 256; if (mode === 1) buf[q + x + 56] = c; else { buf[q + x] = c; buf[q + (mode === 2 ? x + 120 : 255 - x)] = c; } } }
const REC = 27; // Bytes je Zusammenstellung, siehe szene im Player
// Formen der fliegenden Objekte, Flugpläne und Tabellen: [Schlüssel, Bytes]
const extras = S => { const m = new Map(); for (const l of S.list) if (l.plan) { m.set('s' + l.fly.kind, l.fly.kind === 'ball' ? BALLS : Objects.shapes(l.fly.kind)); m.set('p' + l.plan.join(), l.plan); if (l.plan[0] === 2) { m.set('exp', Objects.EXP); m.set('log', Objects.LOG); } } if (S.tube) m.set('tint', new Uint8Array(Objects.SPAN)); if (S.list.some(l => l.pace && !l.moire)) m.set('deep', Objects.painter(Objects.deepMap(S.tube), 0, 0)); if (S.list.some(l => l.moire)) { m.set('wide', Objects.painter(Objects.wideMap(S.tube), 0, 0)); m.set('swing', Objects.swing(S.tube)); m.set('buf', new Uint8Array(40 * S.tube.rows)); } return m; };
const MARGIN = [16, 14, 14, 9, 9, 15, 15, 15, 15, 9, 9, 8, 8]; // Rand um die 13 Knochen beim Löschen auf dem C64, für die größte Figur
const joinTexts = o => texts(o.join, heads(o));
// Mehrere Arten von Körpern im selben Ablauf: Ringe und Breiten aller Arten (72 Bytes je Person), Schattierung (768) nur die, die nicht zuerst gebraucht wird
const spares = o => { const F = families(o); return !o.join || F.length < 2 ? 0 : (o.np || 1) * (72 * F.length + (F.includes(0) && F.includes(1) ? 768 : 0)); };
const joinTail = o => { if (!o.join) return rev(o); const x = joinTexts(o), s = scene(o); return rev(o) + spares(o) + x.tf.tab.length + x.bf.tab.length + sheets(s).reduce((a, q) => a + q.length, 0) + REC * s.list.length + [...extras(s).values()].reduce((a, q) => a + q.length, 0) + 2 * s.map.length + (s.voices ? 32 + 7 * o.sid.hooks.subs.length : 0) + runs(o.join.order) + 64 + (o.kind === 'poly' ? o.join.n * 3 * (o.np || 1) : 0) + (o.join.n - 1) * layout(o.kind, o.np || 1).nc + (x.any ? x.font.length : 0) + (x.low ? x.bi.length + 1 : 0); };
const dataEnd = o => { const s = o.join && scene(o); return layout(o.kind, o.np || 1).end - (s && (joinTexts(o).any || s.sm) ? 1280 : 0) - (s && o.kind === 'poly' && s.list.some(l => l.plan && l.plan[0]) ? 256 : 0); };
// Wo liegen Musik und Bewegung, wie viel Platz bleibt?
function space(o) { const l = layout(o.kind, o.np || 1), from = org(o.tpl) + l.fix + l.nc + joinTail(o), end = dataEnd(o); return o.sid ? Sid.place(o.sid, from, end) : { base: 0, data: from, room: end - from }; }
const runmax = (a, r) => a.map((_, i) => { let m = -1e9; for (let j = Math.max(0, i-r); j <= Math.min(a.length-1, i+r); j++) m = Math.max(m, a[j]); return m; });
const runavg = (a, r) => a.map((_, i) => { let m = 0, n = 0; for (let j = Math.max(0, i-r); j <= Math.min(a.length-1, i+r); j++) { m += a[j]; n++; } return m / n; });
// Sprunghöhe in Metern: beide Füße UND die Hüfte müssen kurz abheben. foot/hip: y nach unten
function jumpLift(foot, hip, dt) {
  const R = Math.max(2, Math.round(.45 / dt)), g = runavg(runmax(foot, R), Math.max(1, R >> 1)), h = foot.map((f, i) => g[i] - f), out = foot.map(() => 0), runs = [];
  for (let i = 0; i < h.length; i++) if (h[i] > .07) { let j = i; while (j + 1 < h.length && h[j+1] > .07) j++;
    const pk = Math.max(...h.slice(i, j+1)), hp = Math.min(...hip.slice(i, j+1)), base = Math.min(hip[Math.max(0, i-1)], hip[Math.min(h.length-1, j+1)]);
    const d = (j - i + 1) * dt; // Flugzeit und Höhe müssen zur Schwerkraft passen: h = g*d*d/8
    if (pk > .09 && d <= .85 && pk > .45 * 9.81 * d * d / 8 && i > 0 && j < h.length - 1 && base - hp > .3 * pk) { for (let q = i; q <= j; q++) out[q] = h[q] * Math.min(1, (h[q] - .06) / .04); runs.push([i, j]); }
    i = j; }
  out.runs = runs; return out;
}

// Welche Körperteile zeigt das Bild? Entschieden wird einmal je Abschnitt und Person, damit nichts flackert.
// want: auto, whole, knee, hip oder bust.
// Ergebnis: leer = ganzer Körper, sonst { legs: 3 bis zum Bildrand, 1 bis zum Knie, 0 bis zur Hüfte, B: Unterkante des Bildes, X: linker/rechter Bildrand, arm: [links, rechts] 1 = Hand nie zu sehen }
const SEEN = .5, share = a => a.reduce((x, y) => x + y, 0) / a.length;
function shown(S, aspect, want = 'auto') {
  const B = 1, y = (s, j) => s.j2[j*2+1], see = (s, j) => s.vis[j] > SEEN && y(s, j) <= B + .02, mid = f => pct(S.map(f), .5);
  const c = { legs: 3, B, X: [0, aspect], arm: [6, 7].map(j => mid(s => s.vis[j]) < .3 ? 1 : 0) };
  if (want === 'whole') return null;
  if (want === 'knee') return { ...c, legs: 1 }; if (want === 'hip') return { ...c, legs: 0 }; if (want === 'bust') return { ...c, legs: 0, bust: .62 };
  if (share(S.map(s => see(s, 13) || see(s, 14) ? 1 : 0)) >= .4) return null;           // Füße sind zu sehen
  // Beine verdeckt, z. B. hinter einem Tisch: Ein Knie läge im Bild oder knapp darunter, ist aber nicht zu sehen
  const top = mid(s => Math.min(y(s, 11), y(s, 12))), sure = mid(s => Math.max(s.vis[11], s.vis[12]));
  if (top <= B ? sure <= SEEN : top < B + .05 && sure < .1) return { ...c, legs: 0 };
  if (mid(s => (y(s, 11) + y(s, 12)) / 2) > B) return c;                                // Knie unter dem Bildrand
  return mid(s => (y(s, 13) + y(s, 14)) / 2) > B ? c : { ...c, legs: 1 };
}
const partOf = c => !c ? 'whole' : c.torso < .9 ? 'bust' : c.leg < .12 ? 'hip' : c.leg <= 1.1 ? 'knee' : 'shin';
// Schnitte für eine Bildpose p (19 Punkte): t Rumpf 0-1, leg je Bein 0 Hüfte, 1 Knie, 2 Knöchel, 3 ganz, arm je Arm 0 Schulter, 1 Ellbogen, 2 Hand.
// edge: Rumpf oder Beine laufen unten aus dem Bild; side: Arme nur nach den seitlichen Bildrändern gekürzt
function cuts(p, c) {
  const X = j => p[j*2], Y = j => p[j*2+1], B = c.B, sy = (Y(2) + Y(3)) / 2, hy = (Y(9) + Y(10)) / 2;
  const t = c.bust || (hy > B ? Math.max(.3, Math.min(1, (B - sy) / Math.max(.001, hy - sy))) : 1);
  let edge = t < 1; const leg = [0, 1].map(k => { if (t < 1) return 0; const J = [9 + k, 11 + k, 13 + k, 15 + k]; let u = 3;
    if (Y(J[0]) >= B) u = 0; else for (let i = 0; i < 3; i++) if (Y(J[i+1]) > B) { u = i === 2 ? 1.99 : i + (B - Y(J[i])) / (Y(J[i+1]) - Y(J[i])); break; }
    if (u < 3 && u < c.legs) edge = true; u = Math.min(u, c.legs); return u < .12 ? 0 : u; });
  const reach = low => [0, 1].map(k => { const out = j => low && Y(j) > B || X(j) < c.X[0] || X(j) > c.X[1], never = c.arm[k] && (low || Y(6 + k) <= B);
    const J = [2 + k, 4 + k, 6 + k]; let u = 2; if (!out(J[2]) && !never) return 2;
    for (let i = 0; i < 2 && u === 2; i++) { const a = J[i], b = J[i+1]; if (!out(b)) continue; let f = 1;
      if (low && Y(b) > B) f = Math.min(f, (B - Y(a)) / (Y(b) - Y(a))); if (X(b) < c.X[0]) f = Math.min(f, (X(a) - c.X[0]) / (X(a) - X(b))); if (X(b) > c.X[1]) f = Math.min(f, (c.X[1] - X(a)) / (X(b) - X(a))); u = i + Math.max(0, f); }
    return Math.max(.4, never ? Math.min(1, u) : u); });
  return { t, leg, arm: reach(true), side: reach(false), edge };
}
// dieselben Schnitte an den Bildpunkten: was fehlt, liegt auf dem letzten sichtbaren Punkt
// hips: Hüftbreite auch dann behalten, wenn der Rumpf vorher endet (Bones+ zeichnet dort die Unterkante)
function trim(p, q, hips = true) {
  const v = p.slice(), lay = (a, b, f) => { v[a*2] = v[b*2] + (v[a*2] - v[b*2]) * f; v[a*2+1] = v[b*2+1] + (v[a*2+1] - v[b*2+1]) * f; }, put = (a, b) => lay(a, b, 0);
  if (q.t < 1) { lay(9, 2, q.t); lay(10, 3, q.t); lay(8, 1, q.t); if (!hips) { put(9, 8); put(10, 8); } }
  for (const k of [0, 1]) { const u = q.leg[k], [h, n, a, z, f] = [9 + k, 11 + k, 13 + k, 15 + k, 17 + k];
    if (u < 3) { if (u <= 1) { lay(n, h, u); put(a, n); } else lay(a, n, u - 1); put(z, a); put(f, a); }
    const w = q.arm[k], [s, e, m] = [2 + k, 4 + k, 6 + k]; if (w <= 1) { lay(e, s, w); put(m, e); } else if (w < 2) lay(m, e, w - 1); }
  return v;
}
const ends = v => Math.max(v[27], v[29], v[31], v[33]);

// Ein Zeitabschnitt: geglättete Bild- und Raumpose zu den Zeiten T; part: Ergebnis von shown()
function prepare(S, T, o, part) {
  const sig = Math.max(0.012, o.smooth), j2 = median3(S, 'j2', 38), j3 = median3(S, 'j3', 63), sc = S.map(s => s.s), one = () => 1;
  if (o.kind === 'bones' && o.bigHead) j2.forEach((v, i) => { v[0] = S[i].j2.ear[0]; v[1] = S[i].j2.ear[1]; });
  const vq = j => j < 17 ? j : j - 4; // Fersen: Sichtbarkeit der Knöchel
  const P = resample(S, T, 38, sig, (i, q) => j2[i][q], (i, q) => S[i].vis[vq(q >> 1)]);
  const cut = part ? P.map(p => cuts(p, part)) : null; if (cut) cut.forEach((q, i) => P[i] = trim(P[i], q, o.kind !== 'bones' || o.plus));
  const slow = resample(S, T, 3, 0.7, (i, q) => q === 0 ? Math.log(sc[i]) : q === 1 ? j2[i][16] : ends(part ? trim(j2[i], cuts(j2[i], part)) : j2[i]), one);
  const M = P.map((p, i) => { const s = Math.exp(slow[i][0]), r = new Float64Array(38);
    for (let j = 0; j < 19; j++) { r[j*2] = (p[j*2] - slow[i][1]) / s; r[j*2+1] = (p[j*2+1] - slow[i][2]) / s; } return r; });
  const foot = M.map(ends), lift = part ? Object.assign(foot.map(() => 0), { runs: [] }) : jumpLift(foot, M.map(r => (r[19] + r[21]) / 2), T.length > 1 ? T[1] - T[0] : .08);
  const W = resample(S, T, 63, sig * 1.35, (i, q) => j3[i][q], (i, q) => q < 51 ? S[i].vis[(q / 3) | 0] : q < 57 ? S[i].vis[0] : S[i].vis[q < 60 ? 13 : 14]);
  // Steht der Fuß? Nur wenn er in Bild UND Raum deutlich höher ist als der andere, gilt er als gehoben
  const raw = [0, 1].map(k => M.map((r, i) => { const b = q => Math.max(r[31 + q*2], r[35 + q*2]), w = W[i], c = q => Math.max(w[46 + q*3], w[58 + q*3]); return Math.min(b(1 - k) - b(k), c(1 - k) - c(k)); }));
  const plant = T.map((_, i) => part ? [0, 0] : [0, 1].map(k => { const t = Math.max(0, Math.min(1, (.17 - raw[k][i]) / .08)); return t * t * (3 - 2 * t); }));
  // Hängen Hände oder Ellbogen tiefer als der Rumpf endet, rückt die ganze Figur um so viel höher
  const over = part ? Math.max(0, pct(M.map((r, i) => Math.max(r[9], r[11], r[13], r[15]) - foot[i]), .98)) : 0;
  return { P, M, W, plant, foot, lift, slow, s: slow.map(q => Math.exp(q[0])), cut: T.map((_, i) => cut && cut[i]), over: T.map(() => over) };
}

// Bones-Fuß: Der hintere Punkt sitzt an der Ferse statt am Knöchel. Steht der Fuß, liegen Ferse und Zehe auf einer Höhe (fl = Boden).
function footFix(v, plant, fl, f, o) {
  for (const k of [0, 1]) { const t = 30 + k*2, a = 26 + k*2, h = 34 + k*2, g = plant[k]; // Zehe, Knöchel, Ferse (x, y)
    v[a] = v[h] * .7 + v[a] * .3; v[a+1] = Math.max(v[h+1], v[a+1] + .02 * f);
    if (fl !== null) { const dy = (fl - v[t+1]) * g; v[t+1] += dy; v[a+1] += dy; }
    const drop = v[t+1] - v[a+1], len = .22 * f, steep = Math.max(0, Math.min(1, 2.4 - 2 * drop / len)); // sehr steil = echter Zehenstand
    if (o.flat !== false) v[a+1] += drop * g * steep; else if (fl !== null) v[a+1] = Math.min(fl, v[a+1]); }
}

const minKey = o => o.minK || (o.kind === 'poly' ? [4, 6, 8][(o.np || 1) - 1] : [2, 3, 4][(o.np || 1) - 1]);
// o.sections: [{start,end}], samples[i].sec = Abschnitt, samples[i].per = Person (fehlt: 0)
// Low Poly unten abgeschnitten: Der C64 rechnet mit einem Byte je Koordinate, darum rücken die unsichtbaren Punkte unter dem Bild zusammen
function sink(v) {
  const Y = j => v[j*2+1], to = (a, b, f) => { v[a*2] = v[b*2] + (v[a*2] - v[b*2]) * f; v[a*2+1] = Y(b) + (Y(a) - Y(b)) * f; }, ys = (Y(2) + Y(3)) / 2, hy = Math.max(Y(8), Y(9)), most = (246 + .25 * ys) / 1.25;
  if (hy > most) { const f = (most - ys) / (hy - ys), c = [8, 9].map(j => [v[j*2], v[j*2+1]]); to(8, 2, f); to(9, 3, f); c.forEach(([x, y], k) => { for (const j of [10, 12, 14]) { v[(j+k)*2] += v[(8+k)*2] - x; v[(j+k)*2+1] += Y(8 + k) - y; } }); }
  for (const k of [0, 1]) for (const [a, b] of [[10, 8], [12, 10], [14, 12], [4, 2], [6, 4]]) if (Y(a + k) > 226) { const f = Y(b + k) < 226 ? (226 - Y(b + k)) / (Y(a + k) - Y(b + k)) : 0; to(a + k, b + k, f); }
  return v;
}
function buildTrack(samples, o) {
  const np = o.np || 1, secs = [];
  o.sections.forEach((q, n) => { const people = [];
    for (let p = 0; p < np; p++) { const raw = samples.filter(s => (s.sec || 0) === n && (s.per || 0) === p && s.t >= q.start - .001 && s.t <= q.end + .001), S = raw.some(s => s.lm) ? analyse(raw, q.aspect || o.aspect) : [];
      if (S.length < 2) { if (np > 1) throw o.sections.length > 1 ? Sid.fail('personsec', { p: p + 1, n: n + 1 }) : Sid.fail('person', { p: p + 1 }); return; } people.push(S); }
    const t0 = Math.max(q.start, Math.min(...people.map(S => S[0].t))), t1 = Math.min(q.end, Math.max(...people.map(S => S[S.length-1].t))); if (t1 - t0 >= .2) secs.push({ people, t0, t1, n, whole: q.whole, part: people.map(S => shown(S, q.aspect || o.aspect, q.part || o.part)) }); });
  if (!secs.length) throw Sid.fail('nobody');
  const dur = secs.reduce((a, s) => a + s.t1 - s.t0, 0), // Posendichte passend zur Bildrate: mehr entpacken als zeigen kostet nur Tempo
    k = o.k || minKey(o);
  const avg = share, clipOf = c => o.sections[c.n].clip || 0, dt = k / PAL, map = [], liftRuns = []; let jumps = 0, count = 0;
  let all = Array.from({ length: np }, () => ({ P: [], M: [], W: [], plant: [], foot: [], lift: [], slow: [], s: [], cut: [], over: [] })); const seen = [];
  for (const c of secs) { const N = c.whole ? Math.max(3, Math.round((c.t1 - c.t0) / dt) + (secs[secs.indexOf(c) + 1] && clipOf(secs[secs.indexOf(c) + 1]) === clipOf(c) ? 0 : 1)) : Math.floor((c.t1 - c.t0) / dt) + 1, T = Array.from({ length: N }, (_, i) => c.t0 + i * dt); map.push({ i0: count, n: N, t0: c.t0, sec: c.n }); count += N;
    c.people.forEach((S, p) => { const q = prepare(S, T, o, c.part[p]); if (c.part[p]) seen.push({ sec: c.n, per: p, part: partOf({ torso: avg(q.cut.map(z => z.t)), leg: avg(q.cut.map(z => (z.leg[0] + z.leg[1]) / 2)) }) }); jumps += q.lift.runs.length; for (const [a, b] of q.lift.runs) liftRuns.push([c.t0 + a * dt, (b - a + 1) * dt, Math.max(...q.lift.slice(a, b + 1))]); for (const z in all[p]) for (const v of q[z]) all[p][z].push(v); }); }
  // Reihenfolge: die nächste (im Bild größte) Person zuerst, sie wird zuletzt gezeichnet
  const order = all.map((_, i) => i).sort((a, b) => avg(all[b].s) - avg(all[a].s));
  if (np > 1) { all = order.map(i => all[i]); // Abstände der Personen zueinander aus dem Bild übernehmen
    for (let i = 0; i < count; i++) { const ms = Math.exp(avg(all.map(q => q.slow[i][0]))), mx = avg(all.map(q => q.slow[i][1])), my = Math.max(...all.map(q => q.slow[i][2]));
      for (const q of all) { const ax = (q.slow[i][1] - mx) / ms, ay = o.level ? 0 : (q.slow[i][2] - my) / ms; q.M[i] = q.M[i].map((v, c) => v + (c & 1 ? ay : ax)); q.foot[i] += ay; } } }
  const flip = o.mirror ? -1 : 1, join = a => a[0].map((_, i) => { const v = new Float64Array(a[0][0].length * np); a.forEach((q, p) => v.set(q[i], p * q[i].length)); return v; });
  const parts = []; for (const q of map) { const c = o.sections[q.sec].clip || 0, l = parts[parts.length-1]; if (l && l.clip === c) l.n += q.n; else parts.push({ clip: c, i0: q.i0, n: q.n }); }
  if (o.join) { for (let c = 0; c < o.join.n; c++) if (!parts[c] || parts[c].clip !== c || parts[c].n < 3) throw Sid.fail('shortclip', { n: c + 1 });
    // ohne Zoomausgleich: jede Aufnahme auf gleiche Personengröße und Mitte bringen
    if (o.kind === 'bones' && !o.follow) for (const c of parts) { const I = Array.from({ length: c.n }, (_, i) => c.i0 + i), sc = avg(all.map(q => avg(I.map(i => q.s[i])))), xs = [], ys = []; for (const q of all) for (const i of I) for (let j = 0; j < NJ; j++) { xs.push(q.P[i][j*2]); ys.push(q.P[i][j*2+1]); }
      const mx = (pct(xs, .004) + pct(xs, .996)) / 2, my = pct(ys, .996); for (const q of all) for (const i of I) { q.P[i] = q.P[i].map((v, k) => (v - (k & 1 ? my : mx)) / sc); q.s[i] /= sc; } } }
  const jt = o.join ? joinTexts(o) : null, floor = jt && jt.low ? FLOOR : 0, roof = jt && jt.top ? ROOF : 0, up = Math.max(0, Math.min(1, o.up || 0));
  let clip = 192, deep = false, keys, extra = null, data = null, models = null, headR = 10, px = 150;
  if (o.kind === 'bones') {
    const big = o.bigHead, B = all.map(({ P, M, plant, lift, s, cut, over }) => (o.follow ? M : P).map((r, i) => { if (cut[i]) { const v = r.slice(), f = o.follow ? 1 : s[i], d = -over[i] * f - (o.level ? ends(r) : 0); for (let j = 0; j < NJ; j++) v[j*2+1] += d; return v; } if (!o.level) { const v = r.slice(); footFix(v, plant[i], null, o.follow ? 1 : s[i], o); return v; } const f = o.follow ? 1 : s[i], low = Math.max(r[27], r[29], r[31], r[33]), d = -low - lift[i] * f, v = r.slice(); for (let j = 0; j < NJ; j++) v[j*2+1] += d;
      footFix(v, plant[i], -lift[i] * f, f, o); return v; }));
    const xs = [], ys = []; B.forEach(A => A.forEach(r => { for (let j = 0; j < NJ; j++) { xs.push(r[j*2]); ys.push(r[j*2+1]); } }));
    const q = 0.004, top = (big ? 14 : YMIN) + roof, base = YMAX - floor, x0 = pct(xs, q), x1 = pct(xs, 1-q), y0 = pct(ys, q), y1 = o.level ? 0 : pct(ys, 1-q);
    const hf = half(o), xmin = hf ? HALFMIN : o.join ? 12 : XMIN, xmax = hf ? HALFMAX : XMAX, xm = hf ? 67 : 124, f = Math.min((hf ? 109 : XMAX - xmin - 4 - (xmin - XMIN)) / (x1 - x0), (base - top) / (y1 - y0)) * (o.size || 1), cx = (x0 + x1) / 2, yb = base - up * Math.max(0, base - top - (y1 - y0) * f);
    px = f * 1.65 * (o.follow ? 1 : avg(all.map(q => avg(q.s)))); headR = Math.max(4, Math.min(10, Math.round(f * .1 * (o.follow ? 1 : avg(all.map(q => avg(q.s))))))); // Kopfkreis passend zur Figur
    keys = join(B.map(A => A.map(r => { const v = new Float64Array(34);
      for (let j = 0; j < NJ; j++) {
        v[j*2] = Math.min(xmax, Math.max(xmin, xm + flip * (r[j*2] - cx) * f));
        v[j*2+1] = Math.min(floor && !j && big ? 158 : base, Math.max((j || !big ? YMIN : 11) + roof, yb - (y1 - r[j*2+1]) * f)); }
      if (o.plus) { v[16] = xm; v[17] = 100; }
      return v; })));
  } else {
    const sexOf = p => (o.sexes && o.sexes[order[p]]) || o.sex, xs = [], ys = [];
    const RR = all.map(({ M, W, plant, foot, lift, cut }, p) => { const Md = Poly.MODELS[sexOf(p)];
      const R = W.map((w, i) => { if (o.mirror) { w = w.slice(); for (let q = 0; q < 63; q += 3) w[q] = -w[q]; for (const [a, b] of [[2,3],[4,5],[6,7],[9,10],[11,12],[13,14],[15,16],[19,20]]) for (let q = 0; q < 3; q++) [w[a*3+q], w[b*3+q]] = [w[b*3+q], w[a*3+q]]; for (let q = 0; q < 3; q++) w[51+q] = -w[51+q]; }
        const r = Poly.retarget(w, Md, o.mirror ? [plant[i][1], plant[i][0]] : plant[i], o.flat !== false, cut[i] && (o.mirror ? { ...cut[i], leg: cut[i].leg.slice().reverse(), arm: cut[i].arm.slice().reverse(), side: cut[i].side.slice().reverse() } : cut[i])), mx = M[i][16] / 1.65;
        r.dx = flip * (np > 1 ? mx : Math.max(-.5, Math.min(.5, mx))); return r; });
      const lows = runavg(R.map(r => r.low), 1);
      const hang = R.map((r, i) => cut[i] && !cut[i].edge ? Math.max(r.p[4][1], r.p[5][1], r.p[6][1], r.p[7][1]) + .035 - r.low : -9), over = hang.some(v => v > 0) ? Math.max(0, pct(hang.filter(v => v > -9), .98)) : 0;
      R.forEach((r, i) => { r.dy = -Math.max(lows[i], r.low) - (cut[i] ? over : 0) + (o.level ? -lift[i] / 1.65 : Math.max(-.6, Math.min(.05, foot[i] / 1.65))); for (let j = 0; j < 16; j++) { if (r.edge && r.p[j][1] + r.dy > .02) continue; xs.push(r.p[j][0] + r.dx); ys.push(r.p[j][1] + r.dy); } ys.push(r.p[0][1] + r.dy - .08); });
      return R; });
    const hf = half(o), cx = np > 1 || hf ? (pct(xs, .003) + pct(xs, .997)) / 2 : 0, wide = np > 1 || hf ? (pct(xs, .997) - pct(xs, .003)) / 2 : pct(xs.map(Math.abs), .997);
    const hi = -pct(ys, .003), f = Math.min((168 - floor - roof) / hi, (hf ? 47 : 104) / wide, all.every(q => q.cut.every(z => z)) ? BIG : 172) * (o.size || 1), lim = (v, a, b) => Math.max(a, Math.min(b, v)), yb = 190 - floor - up * Math.max(0, 168 - floor - roof - hi * f);
    if (deep = RR.some(R => R.some(r => r.edge))) clip = Math.min(192, Math.round(yb) + 2);
    px = f; headR = Math.max(4, Math.min(10, Math.round(f * .06))); const F = families(o); models = Object.fromEntries(F.map(q => [q, RR.map((_, p) => Poly.modelData(sexOf(p), f, o.join ? FAMFAST[q] : o.fast, o.low))])); data = models[Math.max(0, family(styles(o)[0]))] || models[F[0]];
    extra = RR[0].map((_, i) => RR.map(R => { const r = R[i], y = r.yaw; return [r.order & 255, y[0] << 4 | y[1], y[2] << 4 | r.order >> 8 & 1 | (r.order & 2048 ? 8 : 0)]; }));
    keys = join(RR.map(R => R.map(r => { const v = new Float64Array(40); for (let j = 0; j < 20; j++) { const vec = j > 15; let x = r.p[j][0] * f, yy = r.p[j][1] * f;
        if (!vec) { x = lim((hf ? 67 : 124) + x + (r.dx - cx) * f, hf ? 20 : 18, hf ? 115 : 228); yy = lim(yb + yy + r.dy * f, 18 + roof, r.edge ? 999 : 188 - floor); } v[j*2] = x; v[j*2+1] = yy; } return r.edge ? sink(v) : v; })));
    // Steht der Körper gerade, genügt dem C64 für Rumpf und Kopf ein einfacher Vergleich. Gilt er für diese und die nächste Pose samt Mitte, wird es hier vermerkt
    extra.forEach((x, i) => { const a = keys[i], z = keys[Math.min(i + 1, keys.length - 1)]; x.forEach((b, p) => { const up = [RR[p][i].order & 2048, RR[p][i].order & 1024];
      for (const q of Object.keys(models).filter(q => q < 2 || !models[0] && !models[1])) for (const m of [0, .5, 1]) Poly.faces(Array.from(a.subarray(p*40, p*40 + 40), (v, c) => Math.round(v + (z[p*40+c] - v) * m)), b, models[q][p], (n, x, w) => { if (Math.abs(x) > 24 && x > 0 !== w > 0) up[n] = 0; });
      if (up[0]) b[2] |= 4; if (up[1]) b[2] |= 2; }); });
  }
  // grobe Bildrate auf dem C64, an Messungen in VICE angepasst
  // Fehlende Körperteile kosten keine Zeit (gemessen: ohne Beine 3/4, nur Brust 2/5)
  const PART = { shin: .97, knee: .89, hip: .75, bust: .42 }, part = 1 - seen.reduce((a, q) => a + 1 - PART[q.part], 0) / (map.length * np), scale = px; px = o.kind !== 'bones' ? px * part : seen.length ? Math.min(px, 270) : px;
  const cost = st => { const f = st & 7, scan = st & 8, low = st & 16; return o.kind === 'bones' ? (scan ? 1.14 : 1) * (.02 + .028 * px / 165) : f > 5 ? (scan ? 1.13 : 1) * (.034 + .034 * px / 172) : (scan ? .92 : 1) * (low ? scan ? .81 : .86 : 1) * (o.join ? 1.1 : 1) * (.036 + [.108, .088, .086, .066, 0, .064][f] * px / 150); };
  const all1 = styles(o), fps = all1.length / (np * all1.reduce((a, st) => a + cost(st), 0));
  return { kind: o.kind, np, parts, half: half(o), xmin: half(o) ? HALFMIN : o.join ? 12 : XMIN, xmax: half(o) ? HALFMAX : XMAX, floor, roof, clip, deep, plus: !!o.plus && o.kind === 'bones', fps, px: scale, order, k, keys, extra, data, models, headR, map, jumps, liftRuns, seen, t0: map[0].t0 };
}

// ---------- 4-Bit-DPCM, optimaler Weg per Viterbi ----------
function makeLevels(M) {
  const l = []; let prev = 0;
  for (let i = 0; i < 7; i++) { const v = Math.max(prev + 1, Math.round(Math.pow(M, i / 6))); l.push(v); prev = v; }
  return [0, ...l, ...l.map(v => -v), Math.round(prev * 1.3)];
}
function viterbi(target, lv, lo, hi) {
  const N = target.length, n = hi - lo + 1, INF = 1e18;
  let cost = new Float64Array(n), next = new Float64Array(n);
  const from = new Uint8Array(N * n);
  for (let p = 0; p < n; p++) cost[p] = (p + lo - target[0]) ** 2;
  for (let i = 1; i < N; i++) {
    next.fill(INF);
    for (let l = 0; l < 16; l++) { const d = lv[l], pen = l ? 0.25 : 0;
      for (let p = Math.max(0, -d); p < Math.min(n, n - d); p++) { const c = cost[p] + pen; if (c < next[p+d]) { next[p+d] = c; from[i*n+p+d] = l; } } }
    for (let p = 0; p < n; p++) next[p] += (p + lo - target[i]) ** 2;
    [cost, next] = [next, cost];
  }
  let b = 0; for (let p = 1; p < n; p++) if (cost[p] < cost[b]) b = p;
  const total = cost[b], codes = new Uint8Array(N - 1);
  for (let i = N - 1; i > 0; i--) { const l = from[i*n+b]; codes[i-1] = l; b -= lv[l]; }
  return { init: b + lo, codes, cost: total };
}
// ---------- Packung: Huffman, die vorige Stufe derselben Koordinate wählt den Baum ----------
// 16 Bäume zu 15 Knoten; Ziel unter 240 = nächster Knoten, ab 240 = Stufe
function trees(cnt) {
  const c0 = new Uint8Array(240), c1 = new Uint8Array(240), len = [], code = [];
  for (let t = 0; t < 16; t++) { let q = [...Array(16).keys()].map(l => ({ w: cnt[t*16+l] + .02 + l * 1e-6, l })); while (q.length > 1) { q.sort((a, b) => b.w - a.w); const b = q.pop(), a = q.pop(); q.push({ w: a.w + b.w, a, b }); }
    let n = t * 15; const L = new Float64Array(16), C = new Array(16), walk = (o, s) => { if (o.l !== undefined) { L[o.l] = s.length; C[o.l] = s; return 240 + o.l; } const me = n++; c0[me] = walk(o.a, s + '0'); c1[me] = walk(o.b, s + '1'); return me; };
    walk(q[0], ''); len.push(L); code.push(C); }
  return { c0, c1, len, code };
}
const count = (cnt, codes) => { let q = 0; for (const l of codes) { cnt[q*16+l]++; q = l; } };
// Weg mit wenig Abweichung UND wenig Bits: Umgebung +-6 des besten Wegs, Zustand = Lage und vorige Stufe
function thrift(target, base, lv, len, lam, lo, hi) {
  const N = target.length, W = 6, M = 2 * W + 1, INF = 1e18, path = new Int32Array(N); path[0] = base.init; for (let i = 1; i < N; i++) path[i] = path[i-1] + lv[base.codes[i-1]];
  let cost = new Float64Array(M * 16).fill(INF), next = new Float64Array(M * 16); const from = new Uint8Array(N * M * 16), R = new Float64Array(256); for (let q = 0; q < 16; q++) for (let l = 0; l < 16; l++) R[l*16+q] = len[q][l] * lam;
  for (let p = 0; p < M; p++) { const v = path[0] - W + p; if (v >= lo && v <= hi) cost[p*16] = (v - target[0]) ** 2; }
  for (let i = 1; i < N; i++) { const sh = path[i] - path[i-1];
    for (let n = 0; n < M; n++) { const v = path[i] - W + n, d = v < lo || v > hi ? INF : (v - target[i]) ** 2;
      for (let l = 0; l < 16; l++) { const k = n * 16 + l, p = n + sh - lv[l]; if (d === INF || p < 0 || p >= M) { next[k] = INF; continue; }
        let b = INF, bq = 0; const at = p * 16, rl = l * 16; for (let q = 0; q < 16; q++) { const c = cost[at+q] + R[rl+q]; if (c < b) { b = c; bq = q; } } next[k] = b + d; from[i*M*16+k] = bq; } }
    [cost, next] = [next, cost]; }
  let k = 0; for (let q = 1; q < cost.length; q++) if (cost[q] < cost[k]) k = q;
  const codes = new Uint8Array(N - 1); let v = path[N-1] - W + (k >> 4), err = 0;
  for (let i = N - 1; i > 0; i--) { const l = k & 15, q = from[i*M*16+k]; codes[i-1] = l; err += (v - target[i]) ** 2; v -= lv[l]; k = (v - path[i-1] + W) * 16 + q; }
  err += (v - target[0]) ** 2; return { init: v, codes, cost: err };
}
const PAIRS = [[0,0],[0,1],[1,1],[1,2],[2,2]];
// Musterbytes je Helligkeitsstufe: gerade und ungerade Zeile (Schachbrett zwischen zwei Farben)
function patterns(theme) { const c = Poly.THEMES[theme].code, by = (a, b) => (a << 6 | b << 4 | a << 2 | b); return PAIRS.map(([a, b]) => [by(c[a], c[b]), by(c[b], c[a])]); }
function setLook(e, o) {
  const L = e.join && e.join.scene.list[e.join.scene.map[0]]; if (e.kind === 'bones') { e.cfg[0] = L ? L.col[0] : o.color; e.cfg[4] = o.bigHead ? 1 : 0; return; }
  const mono = !L && +o.fast === 5; if (mono) o = { ...o, theme: 'grau' }; const t = Poly.THEMES[o.theme], q = [0, 0, 0, 0]; t.code.forEach((c, i) => q[c] = t.c[i]);
  e.cfg[0] = q[3] | 8; e.cfg[2] = q[1]; e.cfg[3] = q[2]; const at = e.np > 1 ? 384 : 1152; patterns(o.theme).forEach(([a, b], i) => { e.cfg[at + i] = a; e.cfg[at + 8 + i] = b; }); e.theme = o.theme; e.ink = mono ? o.color : null;
  if (mono) { e.cfg[0] = o.color & 7 | 8; e.cfg[2] = e.cfg[3] = o.color; } else if (L && (L.st & 7) > 4) { e.cfg[0] = L.col[0]; e.cfg[2] = L.col[1]; e.cfg[3] = L.col[2]; }
}
// Kopfkreis als Sprite, Mitte bei Spalte/Zeile 10
const headBytes = R => { const b = new Uint8Array(63); for (let y = -R; y <= R; y++) for (let x = -R; x <= R; x++) if (x*x + y*y <= R*R + R) { const q = (y + 10) * 24 + x + 10; b[q >> 3] |= 128 >> (q & 7); } return b; };
const limits = (poly, n1, c, { xmin = XMIN, xmax = XMAX, deep } = {}) => { c %= n1; return poly ? c > 31 ? [-60, 60] : c & 1 ? [16, deep ? 252 : 188] : [16, xmax < 200 ? 118 : 230] : c & 1 ? [YMIN, YMAX] : [xmin, xmax]; };
// Spalten je Teil (bei Join beginnt jede Bewegung mit eigener Startpose)
const items = track => track.parts.flatMap((q, p) => Array.from({ length: track.keys[0].length }, (_, c) => ({ p, c, v: track.keys.slice(q.i0, q.i0 + q.n).map(k => k[c]) })));
function levels(track, I = items(track)) {
  const n1 = track.keys[0].length / (track.np || 1), poly = track.kind === 'poly';
  const deltas = []; for (const { v } of I) for (let i = 1; i < v.length; i++) deltas.push(Math.abs(v[i] - v[i-1]));
  const sorted = Float64Array.from(deltas).sort(), test = I.filter(q => q.c % 5 === 1); let best = null;
  for (const q of [0.98, 0.993, 0.9985]) { const lv = makeLevels(Math.max(7, Math.min(90, sorted[Math.round(q * (sorted.length - 1))]))), v = []; let c = 0; for (const x of test) { const w = viterbi(x.v, lv, ...limits(poly, n1, x.c, track)); v.push(w); c += w.cost; } if (!best || c < best.c) best = { c, lv, v }; }
  best.items = test; return best;
}
// Packt die Spalten I; ways = beste Wege ohne Rücksicht auf die Bits
function squeeze(track, lv, ways, I, lam) {
  const n1 = track.keys[0].length / (track.np || 1), poly = track.kind === 'poly'; let cur = ways.slice(), tr;
  for (let it = 0; it < 3; it++) { const cnt = new Float64Array(256); cur.forEach(e => count(cnt, e.codes)); tr = trees(cnt); if (it < 2) cur = I.map((q, i) => thrift(q.v, ways[i], lv, tr.len, lam, ...limits(poly, n1, q.c, track))); }
  let bits = 0; for (const e of cur) { let q = 0; for (const l of e.codes) { bits += tr.len[q][l]; q = l; } }
  return { enc: cur, tr, bits };
}
const ctrlBits = track => { if (track.kind !== 'poly') return 0; let b = 0; for (const z of track.parts) for (let i = z.i0; i < z.i0 + z.n - 1; i++) for (let p = 0; p < track.np; p++) for (let q = 0; q < 3; q++) b += i > z.i0 && track.extra[i][p][q] === track.extra[i-1][p][q] ? 1 : 9; return b; };
// Gesamtweg: feinste Posendichte wählen, die gepackt noch in den Speicher passt
function make(samples, o, pl) {
  o = settle(o); pl = pl || space(o);
  if (o.join && o.kind === 'poly') { const S = scene(o), T = new Set(S.list.map(l => l.theme)); if (S.all & 8 || T.size > 1 || styles(o).some(v => (v & 7) > 4) || Poly.DARK.some(k => T.has(k))) o = { ...o, vari: true }; o = { ...o, first: o.first || o.theme, theme: scene(o).list[S.map[0]].theme }; } // wechselnde Farben brauchen dunkel, mittel, hell in dieser Reihenfolge
  if (o.join) { const f = scene(o).fit; if (f) { const w = Rhythm.fit(samples, o.sections, o.np || 1, f.P / PAL, f.pace); samples = w.samples; o = { ...o, sections: w.sections, lead: w.lead.map(v => (v || 0) * PAL), rhythm: w.info }; } }
  let last = null; const kmin = minKey(o), kmax = o.kmax || 8;
  const NC = layout(o.kind, o.np || 1).nc; if (pl.room < 600) throw Sid.fail('noroom');
  for (let k = kmin; k <= kmax; k++) {
    const trk = buildTrack(samples, { ...o, k }); trk.k = k; if ((trk.keys.length - 1) * NC / 8 > pl.room && k < kmax) continue; // selbst ein Bit je Wert wäre zu viel
    const L = levels(trk), cb = ctrlBits(trk);
    for (const lam of k === kmax ? [.3, 1, 2.5] : [.3, 1]) { const q = squeeze(trk, L.lv, L.v, L.items, lam), need = (q.bits * NC * trk.parts.length / L.items.length + cb) / 8; last = { need, sec: (trk.keys.length - 1) * k / PAL };
      if (need > pl.room * 1.04) continue;
      const e = encode(trk, { ...o, lam, lv: L.lv, pl }); last.need = e.bits.length; if (e.bits.length <= pl.room) return { trk, enc: e }; }
  }
  throw Sid.fail('long', { s: Math.floor(last.sec * pl.room / last.need * .97) });
}
// Ablauf mit Übergängen: vor jeder Bewegung m Schritte. Mit Takt so lang, dass ihr erster Schlag auf einen Schlag der Musik fällt.
function glide(o, S, order, parts, k, need) {
  const J = o.join, len = Math.max(0, Math.min(2, J.morph || 0)) * PAL, f = S.fit, lead = c => (o.lead && o.lead[c]) || 0, mod = (a, b) => ((a % b) + b) % b, clips = order.flatMap(([c, n], i) => Array.from({ length: n }, (_, rep) => ({ n: i, clip: c, rep }))), T = runs(order), table = new Uint8Array(T), plan = [];
  const s0 = f ? mod(f.phase - lead(clips[0].clip), f.P) : 0; let t = 0, rest = 0;
  // frühester passender Beginn in der Nähe der gewünschten Länge
  // need: so viele Schritte braucht der längste Weg mindestens
  const goal = (from, c) => { const low = len ? Math.max(2, need(from, c)) * k : 0, want = Math.min(63 * k, Math.max(len, low)); if (!f) return want; const a = mod(f.phase - lead(c) - s0 - t, f.P); let g = a + Math.max(0, Math.round((want - a) / f.P)) * f.P; while (g > 63 * k) g -= f.P; if (g < 0) g += f.P; while (len && g < low && g + f.P <= 63 * k) g += f.P; return g; };
  clips.forEach((q, i) => { if (i) { const x = Math.min(i, T - 1), g = i < T ? goal(clips[i-1].clip, q.clip) : 0; if (i < T) table[i] = Math.min(63, Math.round(g / k)); t += table[x] * k; plan[i-1].next = table[x]; } plan.push({ ...q, at: t, len: parts[q.clip].steps * k }); t += parts[q.clip].steps * k; });
  const g = goal(clips[clips.length-1].clip, clips[0].clip); table[0] = Math.min(63, Math.floor(Math.round(g) / k)); plan[plan.length-1].next = table[0]; if (f) rest = Math.max(0, Math.min(255, Math.round(g) - table[0] * k)); return { table, plan, wait: Math.min(255, Math.round(s0)), rest, ticks: t + table[0] * k + rest };
}
// Tabelle: Weg 0-31 vorwärts und rückwärts -> Bewegungsstufe, die ihm am nächsten kommt
const steer = lv => Uint8Array.from({ length: 64 }, (_, i) => { const d = i < 32 ? i : 32 - i; let b = 0; lv.forEach((v, l) => { if (Math.abs(v - d) < Math.abs(lv[b] - d)) b = l; }); return b; });
function encode(track, o) {
  const np = track.np || 1, L = layout(track.kind, np), NC = L.nc, n1 = L.nc1, N = track.keys.length, FB = L.fb, poly = track.kind === 'poly', multi = np > 1, pl = o.pl || space({ ...o, kind: track.kind, np }), P = track.parts;
  const I = items(track), lv = o.lv || levels(track, I).lv, ways = I.map(q => viterbi(q.v, lv, ...limits(poly, n1, q.c, track)));
  const sq = o.draft ? null : squeeze(track, lv, ways, I, o.lam || .3), enc = sq ? sq.enc : ways; let err = 0; for (const r of enc) err += r.cost;
  let steps = 0; const parts = P.map(q => { const r = { i0: q.i0, steps: q.n - 1, s0: steps, bits: 0 }; steps += q.n - 1; return r; });
  const stream = new Uint8Array(steps * FB);
  parts.forEach((q, a) => { for (let i = 0; i < q.steps; i++) for (let p = 0; p < np; p++) { const at = (q.s0 + i)*FB + p*L.fb1; for (let c = 0; c < n1; c++) stream[at + (c >> 1)] |= enc[a*NC + p*n1 + c].codes[i] << (c & 1 ? 0 : 4); if (poly) stream.set(track.extra[q.i0 + i][p], at + 20); } });
  const cfg = new Uint8Array(L.fix + NC + joinTail(o)), addr = org(o.tpl || 2), word = (at, v) => { cfg[at] = v & 255; cfg[at+1] = v >> 8; };
  cfg[1] = track.k; if (poly) { const st = styles({ ...o, kind: 'poly' })[0]; cfg[4] = st & 7; cfg[7] = st >> 3; cfg.set(MARGIN.map(v => Math.ceil(v * track.px / 172) + 1), 240); cfg[254] = Math.min(188, track.clip - 2); cfg[255] = track.clip; } word(5, parts[0].steps); if (!poly) cfg[7] = track.plus ? 8 : 255;
  lv.forEach((v, i) => cfg[8 + i] = v & 255);
  for (let p = 0; p < track.k; p++) lv.forEach((v, i) => cfg[24 + p * 16 + i] = Math.round(v * p / track.k) & 255);
  if (poly) { const put = (D, r, w, sh) => { D.rings.forEach((q, i) => q.forEach((v, j) => cfg[r + i*6 + j] = v & 255)); D.w.forEach((v, i) => cfg[w + i] = v); cfg.set(D.shade, sh); };
    if (!multi) { put(track.data[0], 152, 212, 256); cfg.set(track.data[0].limb, 1024); }
    else { track.data.forEach((D, p) => put(D, 400 + p*840, 460 + p*840, 472 + p*840)); cfg.set(track.data[0].limb, 256); cfg[224] = np; word(226, addr + L.fix); word(230, addr + 400); }
  } else { const hb = headBytes(track.headR); if (o.scan) { cfg[215] = 1; for (let r = 1; r < 21; r += 2) hb.fill(0, r * 3, r * 3 + 3); } cfg.set(hb, 152); if (multi) { cfg[216] = np; word(218, addr + L.fix); } }
  parts.forEach((q, a) => { q.pose = L.fix + a * NC; for (let c = 0; c < NC; c++) cfg[q.pose + c] = enc[a*NC + c].init & 255; });
  const ext = new Uint8Array(EXT), bits = []; let bb = 0, bn = 0; const put1 = b => { bb = bb << 1 | b; if (++bn === 8) { bits.push(bb); bb = bn = 0; } };
  if (sq) { parts.forEach((z, a) => { const q = new Uint8Array(NC); z.bits = bits.length;
      for (let i = 0; i < z.steps; i++) { for (let c = 0; c < NC; c++) { const l = enc[a*NC + c].codes[i]; for (const w of sq.tr.code[q[c]][l]) put1(w === '1' ? 1 : 0); q[c] = l; }
        if (poly) for (let p = 0; p < np; p++) for (let b = 0; b < 3; b++) { const v = track.extra[z.i0+i][p][b] & 255; if (i && v === (track.extra[z.i0+i-1][p][b] & 255)) put1(0); else { put1(1); for (let w = 7; w >= 0; w--) put1(v >> w & 1); } } }
      while (bn) put1(0); }); ext.set(sq.tr.c0, 77); ext.set(sq.tr.c1, 317); }
  ext[0] = pl.data & 255; ext[1] = pl.data >> 8; ext[4] = ext[7] = 0x4c; ext[11] = NC; ext[12] = 3 * np; let music = null;
  if (o.sid) { const s = o.sid, d = pl.base - s.base; ext[2] = s.rate; ext[3] = s.song - 1; ext[5] = s.init + d & 255; ext[6] = s.init + d >> 8; ext[8] = s.play + d & 255; ext[9] = s.play + d >> 8; ext[10] = s.zp.length; ext.set(s.zp, 13);
    music = { base: pl.base, bytes: Sid.moved(s, pl.base), name: s.name, author: s.author, released: s.released, song: s.song, songs: s.songs, from: s.base, init: s.init + d, play: s.play + d, load: (s.avg + 420 + 70 * s.zp.length) * s.hz / 985248 }; }
  let jext = null, join = null;
  let at = L.fix + NC * parts.length; const modes = dbls({ ...o, kind: track.kind, np }); ext[557] = modes[0] || (track.half ? 1 : 0); if (modes.includes(3)) { ext[558] = addr + at & 255; ext[559] = addr + at >> 8; cfg.set(REV(poly), at); at += 256; if (o.join && o.join.mix) { cfg.set(REV(false), at); at += 256; } }
  const spare = [0, 0, 0, 0, 0, o.bigHead ? track.headR || 10 : 0]; // Adressen der Ringe je Art, zweite Schattierung und zu welcher Art die erste gehört, Kopf der Strichmännchen
  if (spares({ ...o, kind: track.kind, np })) { const F = Object.keys(track.models).map(Number), now = Math.max(0, F.find(f => track.models[f] === track.data)); spare[4] = now === 2 ? F[0] : now;
    for (const f of F) { spare[f] = addr + at; for (const D of track.models[f]) { D.rings.forEach(q => q.forEach(v => cfg[at++] = v & 255)); D.w.forEach(v => cfg[at++] = v); } }
    if (now === 2) track.models[F[0]].forEach((D, p) => cfg.set(D.shade, multi ? 472 + p*840 : 256)); if (F.includes(0) && F.includes(1)) { spare[3] = addr + at; for (const D of track.models[1 - spare[4]]) { cfg.set(D.shade, at); at += 768; } } }
  if (o.join) { const J = o.join, x = joinTexts(o), first = heads({ ...o, kind: track.kind, np }), tn = x.tn, S = scene({ ...o, kind: track.kind, np }), order = J.order.slice(0, MAXORDER).map(([c, n]) => [c, Math.max(1, Math.min(255, n | 0))]), ones = n => (1 << n) - 1;
    jext = new Uint8Array(JEXT); const fa = addr + at, ta = fa + x.font.length; if (x.any) { cfg.set(x.font, at); at += x.font.length; } if (x.low) { cfg.set(x.bi, at); cfg[at + x.bi.length] = 255; }
    const put = a => { if (!a.length) return 0; const w = addr + at; cfg.set(a, at); at += a.length; return w; }; if (x.low) at += x.bi.length + 1;
    const tp = put(x.tf.tab), bp = put(x.bf.tab), ad = new Map(sheets(S).map(a => [a.join(), put(a)])), fp = S.fig.length ? ad.get(S.fig.join()) : 0, gp = S.grid.length ? ad.get(sheet(S).join()) : 0, ex = new Map([...extras(S)].filter(([k]) => k[0] !== 'p').map(([k, a]) => [k, put(a)])), done = S.tube && [['deep', 'deepMap', 0xd800 + 40 * S.tube.a], ['wide', 'wideMap', ex.get('buf')]].forEach(([k, f, to]) => { if (ex.has(k)) cfg.set(Objects.painter(Objects[f](S.tube), to, ex.get('tint')), ex.get(k) - addr); }), pp = new Map(S.list.filter(l => l.plan).map(l => { const a = l.plan.slice(), w = ex.get('s' + l.fly.kind); a[4] = w & 255; a[5] = w >> 8; return [l.plan.join(), a]; }).map(([k, a], i, A) => [k, A.findIndex(q => q[0] === k) === i ? a : null]).filter(q => q[1]).map(([k, a]) => [k, put(a)])), way = glide(o, S, order, parts, track.k, (() => { const end = parts.map((q, a) => Array.from({ length: NC }, (_, c) => enc[a*NC + c].codes.reduce((v, l) => v + lv[l], enc[a*NC + c].init))), top = Math.max(...lv) * .6; return (a, b) => Math.min(24, 1 + Math.ceil(end[a].reduce((m, v, c) => Math.max(m, Math.abs(v - enc[b*NC + c].init)), 0) / top)); })()), mp = put(way.table), lp = put(way.levels = steer(lv)), cp = put(poly ? parts.flatMap(q => track.extra[q.i0].flatMap(x => Array.from(x.slice(0, 3), v => v & 255))) : []), lo = v => v & 255, up = v => v >> 8, recs = S.list.map(l => { const f = l.fig.length ? ad.get(l.fig.join()) : 0, g = l.grid.length ? ad.get(sheet(l).join()) : 0, p = l.plan ? pp.get(l.plan.join()) : 0; if (l.pace) { const w = ex.get(l.moire ? 'wide' : 'deep'), z = g + l.grid.length; return put([l.fl, 0, 0, lo(w), up(w), 0, 0, lo(g), up(g), lo(z), up(z), Math.min(l.pace[1], l.grid.length - 1), l.pace[0], l.moire ? 1 : 0, l.back, l.pace[2] || 0, l.pace[3] || 0, l.moire ? Objects.SPAN - 1 : 12, 0, ...l.col, l.dbl, l.st, lo(p), up(p), 0]); } return put([l.fl, l.fig.length, l.fs, lo(f), up(f), l.gs, l.grid.length, lo(g), up(g), ...l.flow, ...l.col, l.dbl, l.st, lo(p), up(p), 0]); }), xl = put(S.map.map(i => lo(recs[i]))), xh = put(S.map.map(i => up(recs[i]))), vp = S.voices ? put(Sid.tap(o.sid.hooks, addr + at)) : 0, tb = tn * (x.wide ? 48 : 24), tm = x.top ? x.tf.m : 0, bm = x.low ? x.bf.m : 0;
    jext.set([spare[0], spare[1], spare[2], spare[3]].flatMap(v => [v & 255, v >> 8]).concat(spare[4], spare[5], 0), 639); jext.set([S.fl, tm, x.tf.inc, x.tf.n, lo(tp), up(tp), lo(tb), up(tb), bm, x.bf.inc, x.bf.n, lo(bp), up(bp), S.fig.length, S.fs, lo(fp), up(fp), S.tk, lo(S.inc), up(S.inc), lo(S.ph), up(S.ph), x.top ? 2 : 1, x.low ? 23 : 25, S.sm, 0, 0, tm === 2 ? 255 : 0, bm === 2 ? 255 : 0, S.gs, S.grid.length, lo(gp), up(gp), ...S.flow, lo(mp), up(mp), way.table.length, lo(lp), up(lp), way.wait, way.rest, lo(cp), up(cp), S.voices ? 1 : 0, lo(vp), up(vp), S.all, lo(xl), up(xl), lo(xh), up(xh), Objects.bottom(S.low), ...[ex.get('exp') || 0, ex.get('log') || 0, Math.round(S.beatlen * 256)].flatMap(v => [lo(v), up(v)]), S.tube ? S.tube.a : x.top ? 2 : 1, S.tube ? S.tube.a + S.tube.b : 0, S.tube ? S.tube.b + 1 : x.low ? 23 : 25, ...[ex.get('swing') || 0, ex.has('buf') ? ex.get('buf') - 40 * S.tube.a : 0, ex.get('tint') || 0].flatMap(v => [lo(v), up(v)])], 563); if (vp) music.bytes = Sid.wire(music.bytes, o.sid.hooks, vp);
    const off = 24 - x.pad, hi = x.sw.findIndex(v => v + off > 255), ms = ones(tn) << first; jext.set([first, tn, half({ ...o, kind: track.kind, np }) && modes[0] < 2 ? first && 1 : ones(first), ms, x.wide ? 48 : 24, x.wide ? ms : 0, tm === 2 ? 0 : (J.top && J.top.color) || 1, x.sw.length, hi < 0 ? 255 : hi, x.low ? 1 : 0, (J.bottom && J.bottom.speed) || 2, bm === 2 ? 0 : (J.bottom && J.bottom.color) || 1, order.length, fa & 255, fa >> 8, ta & 255, ta >> 8]);
    jext.set(x.ti, JO.top); x.sw.forEach((v, i) => jext[JO.sw + i] = v + off & 255); order.forEach(([c, n], i) => { jext[JO.ord + i] = c; jext[JO.rep + i] = n; });
    parts.forEach((q, i) => { for (const [k, v] of [['p', addr + q.pose], ['s', pl.data + q.bits], ['k', q.steps]]) { jext[JO[k + 'lo'] + i] = v & 255; jext[JO[k + 'hi'] + i] = v >> 8; } });
    join = { order, texts: x, scene: S, top: J.top, bottom: J.bottom, first, mix: !!J.mix, ...way, lead: o.lead || [], rhythm: o.rhythm || null }; }
  if (at > cfg.length && !o.join) throw new Error('cfg'); if (o.join && pl.data < addr + cfg.length && pl.data >= addr) throw new Error('Tabellen überlappen die Bewegung'); if (music && music.base < addr + cfg.length && music.base + music.bytes.length > addr) throw new Error('Tabellen überlappen die Musik');
  const e = { kind: track.kind, np, k: track.k, cfg, ext, jext, join, parts, dbl: join ? null : ext[557], half: track.half, plus: track.plus, end: dataEnd({ ...o, kind: track.kind, np }), bits: Uint8Array.from(bits), data0: pl.data, addr, big: !!o.bigHead, room: pl.room, music, stream, steps, rms: Math.sqrt(err / (N * NC)), seconds: steps * track.k / PAL, data: track.data, models: track.models, clip: track.clip, headR: track.headR, map: track.map, fps: track.fps * (1 - (music ? music.load : 0)) * (join ? sceneCost(join) : 1) };
  e.size = image(e, o.tpl || 2).length + (o.tpl || 2);
  setLook(e, o);
  if (modes.includes(3)) { // Spiegelbild: nur die Spalten und Zeilen kopieren, die die Figur je benutzt
    const s = new Sim(e), q = [255, 0, 191, 0]; if (poly) for (let t = 0; t < Math.max(e.steps * e.k, Math.min(join ? join.ticks : 0, 2 * e.steps * e.k)); t += 2) s.outline(t).forEach(z => z.forEach(([x, y]) => { q[0] = Math.min(q[0], x * 2 - 2); q[1] = Math.max(q[1], x * 2 + 3); q[2] = Math.min(q[2], y * 2 - 2); q[3] = Math.max(q[3], y * 2 + 3); })); else for (const p of s.pos) for (let j = o.bigHead ? 1 : 0; j < NJ; j++) { q[0] = Math.min(q[0], p[j*2] - 4); q[1] = Math.max(q[1], p[j*2] + 4); q[2] = Math.min(q[2], p[j*2+1] - 5); q[3] = Math.max(q[3], p[j*2+1] + 5); }
    const c0 = Math.max(1, Math.floor(q[0]) >> 3), c1 = Math.min(15, Math.ceil(q[1]) >> 3), y0 = Math.max(0, Math.floor(q[2])), y1 = Math.min(191, Math.ceil(q[3])); ext[560] = c0; ext[561] = c1; for (let t = 0; t < 3; t++) { const a = Math.max(0, y0 - t * 64), b = Math.min(63, y1 - t * 64); ext[562 + t] = b < a ? 0 : a; ext[565 + t] = b < a ? 255 : b; }
    e.fps = 1 / (1 / e.fps + (c1 - c0 + 1) * (y1 - y0 + 5) * 21 / 985248 * modes.filter(m => m === 3).length / modes.length); }
  if (poly) { const s = new Sim(e); let x0 = 999, x1 = 0, y0 = 999, y1 = 0; for (let t = 0; t < Math.max(e.steps * e.k, Math.min(join ? join.ticks : 0, 2 * e.steps * e.k)); t += 2) for (const q of s.outline(t)) for (const [x, y] of q) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
    const yl = track.roof / 2, yh = 95 - Math.ceil(track.floor / 2); if (track.deep) y1 = Math.min(y1, yh); // unten wird ohnehin abgeschnitten
    e.bounds = [x0, x1, y0, y1];
    if (x0 < 4 || x1 > (track.half ? 62 : 124) || y0 < yl || y1 > yh) { const g = (o.margin || 0) + 6, up = y1 > yh ? (y1 - yh) * 2 : 0; if (g > 46) throw Sid.fail('offscreen'); // Rand vergrößern bzw. alles etwas anheben
      const lift = { ...track, keys: track.keys.map(k => k.map((v, c) => c % 40 > 31 ? v : c & 1 ? Math.max(18 + track.roof + (y0 < yl ? g : 0), v - up) : track.half ? Math.max(18 + g / 2, Math.min(117 - g / 2, v)) : Math.max(18 + g, Math.min(228 - g, v)))) }; return encode(lift, { ...o, lv: null, margin: g }); } }
  return e;
}

// Alles hinter dem Player: Einstellungen, Musik und Bewegung an ihren Plätzen, Lücken mit 0
function image(e, tplLen) {
  const a0 = org(tplLen), end = Math.max(a0 + e.cfg.length, e.data0 + e.bits.length, e.music ? e.music.base + e.music.bytes.length : 0), g = new Uint8Array(end - a0);
  g.set(e.cfg); if (e.music) g.set(e.music.bytes, e.music.base - a0); g.set(e.bits, e.data0 - a0); return g;
}
function buildPRG(tpl, e) {
  const tail = image(e, tpl.length), out = new Uint8Array(tpl.length + tail.length); out.set(tpl); out.set(e.ext, tpl.length - EXT); if (e.jext) out.set(e.jext, tpl.length - EXT - JEXT); out.set(tail, tpl.length);
  if (e.bits.length > e.room || out.length - 2 + 0x0801 > e.end) throw Sid.fail('nofit');
  return out;
}
// Join im Quelltext: Startposen, Schrift, Lauftext und die Tabellen des Ablaufs
function joinData(e, L, en, c) {
  const d = [], x = e.join.texts, at = L.fix + L.nc * e.parts.length; for (let p = 1; p < e.parts.length; p++) d.push((en ? '; start pose of motion ' : '; Startpose Bewegung ') + (p + 1), c(e.parts[p].pose, e.parts[p].pose + L.nc, 2));
  let q = at; const add = (n, de, eng) => { if (n) d.push('; ' + (en ? eng : de), c(q, q + n, 16)); q += n; }, S = e.join.scene;
  add(x_rev(e) ? e.join.mix ? 512 : 256 : 0, 'Tabelle: Byte von links nach rechts gedreht', 'table: byte turned from left to right'); { const F = Object.keys(e.models || {}), n = e.join.scene.list.length && F.length > 1 ? F.length : 0; add(72 * n * e.np, 'Ringe und Breiten aller Koerper, 72 Bytes je Person', 'rings and widths of all bodies, 72 bytes per person'); add(n && F.includes('0') && F.includes('1') ? 768 * e.np : 0, 'Schattierung des zweiten Koerpers', 'shading of the second body'); } add(x.any ? x.font.length : 0, 'benutzte Zeichen zu 8 Bytes', 'characters used, 8 bytes each'); add(x.low ? x.bi.length + 1 : 0, 'Lauftext: Nummern der Zeichen, 255 = Ende', 'scroller: character numbers, 255 = end'); add(x.tf.tab.length, 'Farben des oberen Texts', 'colours of the top text'); add(x.bf.tab.length, 'Farben des Lauftexts', 'colours of the scroller');
  sheets(S).forEach(a => add(a.length, 'Farbverlauf fuer Figur oder Streifen', 'colour gradient for figure or stripes')); for (const [k, a] of [...extras(S)].sort((a, b) => (a[0][0] === 'p') - (b[0][0] === 'p'))) add(a.length, ...({ s: ['Formen der fliegenden Objekte, 64 Bytes je Sprite: ' + k.slice(1), 'shapes of the flying objects, 64 bytes per sprite: ' + k.slice(1)], e: ['Kreisbahn: Entfernung zum Logarithmus', 'orbit: distance for a logarithm'], l: ['Kreisbahn: Logarithmus von 1 / |cos|, 256 = ganzer Kreis', 'orbit: logarithm of 1 / |cos|, 256 = full circle'], t: ['Tunnel, Moire: Farbe je Tiefe, wird bei jedem Schritt neu gefuellt', 'tunnel, moire: colour of each depth, filled again with every step'], d: ['Tunnel: Malcode, je Tiefe LDA Farbe ($ad) und fuer ihre Zellen STA Farb-RAM ($8d), am Ende RTS', 'tunnel: painting code, for each depth LDA colour ($ad) and STA colour RAM ($8d) for its cells, RTS at the end'], w: ['Moire: Malcode wie beim Tunnel, malt in den Puffer', 'moire: painting code as for the tunnel, paints into the buffer'], p: ['Flugplan: Art, Form, Schalter, Formen, Adresse, Mitte; je 8 Bytes Farbe, x, x/256, y, Tempo x (3), Tempo y (2), Abstand zum zweiten Objekt (3)', 'flight plan: type, shape, switches, shapes, address, centre; 8 bytes each: colour, x, x/256, y, speed x (3), speed y (2), distance to the second object (3)'] , x: ['Moire: 81 Quadrate, Bahn der Mittelpunkte x und y (je 64)', 'moire: 81 squares, orbit of the centres x and y (64 each)'], b: ['Moire: Puffer fuer die Farben', 'moire: buffer for the colours'] })[k === 'swing' ? 'x' : k[0]]); add(e.join.table.length, 'Uebergang vor jeder Bewegung: Anzahl Schritte', 'transition before each motion: number of steps'); add(64, 'Weg 0-31 vor und zurueck -> Bewegungsstufe', 'way 0-31 forwards and backwards -> motion level'); add(e.kind === 'poly' ? e.parts.length * 3 * e.np : 0, 'Steuerbytes am Anfang jeder Bewegung', 'control bytes at the start of each motion');
  S.list.forEach((_, i) => add(REC, 'Effekte ' + (i + 1) + ': Schalter, Figur (Anzahl, Tempo, Verlauf), Streifen/Tunnel (Tempo, Anzahl, Verlauf, 10 x Richtung), Farben der Figur (3), Verdoppeln, -, Flugplan. Tunnel und Moire: ab Byte 3 Karte, 7 Anfang und 9 Ende des Verlaufs, 11 Farben je Schritt, 12 Bilder je Schritt, 13 Art, 14 Richtung, 15 Tempo der Mittelpunkte', 'effects ' + (i + 1) + ': switches, figure (number, speed, gradient), stripes/tunnel (speed, number, gradient, 10 x direction), colours of the figure (3), doubling, -, flight plan. Tunnel and moire: from byte 3 map, 7 start and 9 end of the gradient, 11 colours per step, 12 frames per step, 13 kind, 14 direction, 15 speed of the centres')); add(S.map.length, 'Effekte je Eintrag, unteres Byte', 'effects per entry, low byte'); add(S.map.length, 'oberes Byte', 'high byte');
  if (S.voices) { add(32, 'Kopie der SID-Register fuer die Lichtorgel', 'copy of the SID registers for the light organ'); add(e.cfg.length - q, 'Die Musik springt hierher: Wert in den SID und in die Kopie schreiben', 'the music jumps here: write the value to the SID and to the copy'); } return d;
}
function joinHead(e, en, by) {
  const j = e.jext, b = (n, i, de, eng) => (n + '        ').slice(0, 8) + '!byte ' + String(j[i]).padEnd(18) + '; ' + (en ? eng : de), hx = v => '$' + v.toString(16).padStart(4, '0'), wd = (n, i) => n + '    !word ' + hx(j[i] | j[i+1] << 8), tab = (n, a, l, de, eng) => (n + ' '.repeat(32)).slice(0, 32) + '; ' + (en ? eng : de) + '\n' + by(j.subarray(a, a + l), 16);
  return [b('j_first', 0, 'erstes Sprite des oberen Texts, davor die Koepfe', 'first sprite of the top text, heads come before'), b('j_tn', 1, 'Anzahl Sprites oben, 0 = kein Text', 'number of top sprites, 0 = no text'), b('j_hm', 2, 'Maske der Koepfe', 'mask of the heads'), b('j_tm', 3, 'Maske der oberen Text-Sprites', 'mask of the top text sprites'), b('j_tw', 4, 'Abstand der oberen Sprites', 'distance of the top sprites'), b('j_tx', 5, 'Maske: breit', 'mask: wide'), b('j_tc', 6, 'Farbe oben', 'top colour'), b('j_sn', 7, 'Stellen der Pendelbewegung', 'positions of the swing'), b('j_sh', 8, 'ab hier ist x groesser als 255', 'from here on x is above 255'), b('j_bo', 9, '1 = Lauftext unten', '1 = scroller at the bottom'), b('j_bs', 10, 'Tempo unten in Pixeln je Bild', 'bottom speed in pixels per frame'), b('j_bc', 11, 'Farbe unten', 'bottom colour'), b('j_no', 12, 'Eintraege in der Ablaufliste', 'entries in the sequence list'),
    'j_font  !word ' + hx(j[13] | j[14] << 8), 'j_txt   !word ' + hx(j[15] | j[16] << 8), tab('j_top', 17, 24, 'oberer Text: Nummern der Zeichen', 'top text: character numbers'), tab('j_sw', 41, 250, 'Pendelbewegung: x je Bild', 'swing: x per frame'), tab('j_ord', 291, 64, 'Ablauf: welche Bewegung', 'sequence: which motion'), tab('j_rep', 355, 64, 'Ablauf: wie oft', 'sequence: how many times'),
    ...[['j_plo', 'Startposen, unteres Byte', 'start poses, low byte'], ['j_phi', 'oberes Byte', 'high byte'], ['j_slo', 'gepackte Daten, unteres Byte', 'packed data, low byte'], ['j_shi', 'oberes Byte', 'high byte'], ['j_klo', 'Anzahl Schritte, unteres Byte', 'number of steps, low byte'], ['j_khi', 'oberes Byte', 'high byte']].map(([n, de, eng], i) => tab(n, 419 + i * 24, 24, de, eng)),
    b('e_fl', 563, 'Effekte: 1 Lichtorgel 2 Puls 4 fliegende Objekte 8 Regenbogen 16 Streifen 32 Tunnel oder Moire', 'effects: 1 light organ 2 pulse 4 flying objects 8 rainbow 16 stripes 32 tunnel or moire'), ...[['tm', 'oben: 0 fest, 1 blinken, 2 Farben laufen', 'top: 0 solid, 1 blink, 2 running colours'], ['ts', 'Tempo', 'speed'], ['tn', 'Anzahl Farben', 'number of colours']].map(([n, de, eng], i) => b('e_' + n, 564 + i, de, eng)), wd('e_tp', 567), wd('e_tb', 569), b('e_bm', 571, 'unten: ebenso', 'bottom: the same'), b('e_bs', 572, 'Tempo', 'speed'), b('e_bn', 573, 'Anzahl Farben', 'number of colours'), wd('e_bp', 574), b('e_fn', 576, 'Farben der Figur', 'colours of the figure'), b('e_fs', 577, 'Tempo', 'speed'), wd('e_fp', 578), b('e_tk', 580, 'Takt: 0 fest, 1 dritte SID-Stimme', 'beat: 0 fixed, 1 third SID voice'), wd('e_tr', 581), wd('e_ph', 583), b('e_r0', 585, 'erste Zeile der Figur', 'first row of the figure'), b('e_r1', 586, 'Zeile dahinter', 'row behind the last'), b('e_sm', 587, 'Maske der Lichtpunkte', 'mask of the light spots'), wd('e_sp', 588), b('e_ti', 590, '255 = Buchstaben ausgestanzt', '255 = letters cut out'), b('e_bi', 591, 'ebenso unten', 'the same at the bottom'), b('e_gs', 592, 'Streifen: Tempo', 'stripes: speed'), b('e_gn', 593, 'Anzahl Farben', 'number of colours'), wd('e_gp', 594), tab('e_gm', 596, 10, 'Richtung: Versatz im Verlauf je Streifen', 'direction: offset in the gradient per stripe'), wd('e_mp', 606), b('e_mn', 608, 'Laenge der Tabelle der Uebergaenge', 'length of the table of transitions'), wd('e_ml', 609), b('e_mw', 611, 'Bilder bis zum ersten Schlag', 'frames until the first beat'), b('e_mr', 612, 'Bilder Pause am Ende der Liste, damit der Takt stimmt', 'frames to wait at the end of the list to stay on the beat'), wd('e_mc', 613), b('e_vc', 615, 'Lichtorgel: 1 = alle drei Stimmen des SIDs', 'light organ: 1 = all three voices of the SID'), wd('e_vs', 616), b('e_al', 618, 'alle Effekte, die im Ablauf vorkommen', 'all effects used in the sequence'), wd('e_xl', 619), wd('e_xh', 621), b('e_yb', 623, 'fliegende Objekte: untere Grenze', 'flying objects: lower limit'), wd('e_et', 624), wd('e_lt', 626), wd('e_bl', 628), b('e_ra', 630, 'Tunnel, Moire: erste Zeile', 'tunnel, moire: first row'), b('e_rs', 631, 'erste + letzte Zeile', 'first + last row'), b('e_rz', 632, 'letzte Zeile + 1', 'last row + 1'), wd('e_mo', 633), wd('e_mb', 635), wd('e_tc', 637), wd('e_r0f', 639), wd('e_r1f', 641), wd('e_r2f', 643), wd('e_sa', 645), b('e_sf', 647, 'Schattierung gehoert zu: 0 fein, 1 Vierkant', 'shading belongs to: 0 fine, 1 box model'), b('e_kr', 648, 'Kopf der Strichmaennchen: Radius', 'head of the stick figures: radius'), b('e_frei', 649, 'frei', 'free')].join('\n');
}
const x_rev = e => e.ext[558] | e.ext[559] << 8;
function buildASM(src, e, name, lang) {
  const en = lang === 'en';
  const by = (a, w) => { const l = []; for (let i = 0; i < a.length; i += w) l.push('        !byte ' + Array.from(a.subarray(i, i + w), v => '$' + v.toString(16).padStart(2, '0')).join(',')); return l.join('\n'); };
  const L = layout(e.kind, e.np), c = (a, b, w) => by(e.cfg.subarray(a, b), w), poly = e.kind === 'poly', multi = e.np > 1, ppl = [...Array(e.np).keys()];
  const d = [(en ? '; colours/options, frames per step, number of steps (lo/hi)' : '; Farben/Optionen, Bilder je Schritt, Anzahl Schritte (lo/hi)'), c(0, 8, 8), (en ? '; motion levels' : '; Bewegungsstufen'), c(8, 24, 16), (en ? '; in-between values per phase' : '; Zwischenstufen je Phase'), c(24, 152, 16),
    ...(poly ? multi ? [(en ? '; working copy of rings and widths' : '; Arbeitskopie Ringe und Breiten'), c(152, 224, 12), (en ? '; people, addresses: start poses, motion, models' : '; Personen, Adressen: Startposen, Bewegung, Modelle'), c(224, 256, 8), (en ? '; limb shading: 64 angles x 2 sides' : '; Schattierung der Glieder: 64 Winkel x 2 Seiten'), c(256, 384, 16), (en ? '; fill patterns even/odd line' : '; Fuellmuster gerade/ungerade Zeile'), c(384, 400, 8),
        ...ppl.flatMap(p => [(en ? '; model of person ' + (p + 1) + ': rings' : '; Modell Person ' + (p + 1) + ': Ringe'), c(400 + p*840, 460 + p*840, 6), (en ? '; half widths' : '; halbe Breiten'), c(460 + p*840, 472 + p*840, 12), (en ? '; shading: 8 strips x 16 rotations x 6 sides' : '; Schattierung: 8 Streifen x 16 Drehungen x 6 Seiten'), c(472 + p*840, 1240 + p*840, 6)])]
      : [(en ? '; body rings: a1,a2,b0,b1,b2,b3 (64 = 1.0)' : '; Koerperringe: a1,a2,b0,b1,b2,b3 (64 = 1.0)'), c(152, 212, 6), (en ? '; half widths: arm 4, leg 5, neck 2, heel' : '; halbe Breiten: Arm 4, Bein 5, Hals 2, Ferse'), c(212, 256, 12), (en ? '; shading: 8 strips x 16 rotations x 6 sides' : '; Schattierung: 8 Streifen x 16 Drehungen x 6 Seiten'), c(256, 1024, 6), (en ? '; limb shading: 64 angles x 2 sides' : '; Schattierung der Glieder: 64 Winkel x 2 Seiten'), c(1024, 1152, 16), (en ? '; fill patterns even/odd line' : '; Fuellmuster gerade/ungerade Zeile'), c(1152, 1200, 8)]
      : [(en ? '; head sprite' : '; Kopf-Sprite'), c(152, 215, 3), c(215, 216, 1), ...(multi ? [(en ? '; people, addresses: start poses, motion' : '; Personen, Adressen: Startposen, Bewegung'), c(216, 224, 8)] : [])]),
    (en ? '; start pose' + (multi ? 's' : '') : '; Startpose' + (multi ? 'n' : '')), c(L.fix, L.fix + L.nc, 2), ...(!e.join && x_rev(e) ? [(en ? '; table: byte turned from left to right' : '; Tabelle: Byte von links nach rechts gedreht'), c(L.fix + L.nc, L.fix + L.nc + 256, 16)] : []), ...(e.join ? joinData(e, L, en, c) : [])];
  const ascii = t => t.replace(/[^\x20-\x7e]/g, '_'), hx = v => '$' + v.toString(16).padStart(4, '0'), m = e.music, blocks = [[e.data0, [(en ? '; ---- motion, packed: ' + e.steps + ' steps of ' + e.k + ' frames' + (multi ? ' x ' + e.np + ' people' : '') : '; ---- Bewegung, gepackt: ' + e.steps + ' Schritte zu ' + e.k + ' Bildern' + (multi ? ' x ' + e.np + ' Personen' : '')), '* = ' + hx(e.data0), 'stream', by(e.bits, 16)]]];
  if (m) blocks.push([m.base, [(en ? '; ---- music: ' : '; ---- Musik: ') + ascii(m.name + ' / ' + m.author + ' / ' + m.released), ';      ' + (m.base === m.from ? (en ? 'at its original address ' : 'an der Originaladresse ') + hx(m.base) : (en ? 'moved from ' : 'verschoben von ') + hx(m.from) + (en ? ' to ' : ' nach ') + hx(m.base)), '* = ' + hx(m.base), 'music', by(m.bytes, 16)]]);
  blocks.sort((a, b) => a[0] - b[0]); for (const b of blocks) d.push(...b[1]); d.push('');
  const x = e.ext, xb = (a, b, w = 16) => by(x.subarray(a, b), w), ext = ['x_str   !word stream            ' + (en ? '; start of the packed motion' : '; Anfang der gepackten Bewegung'), 'x_rate  !byte ' + x[2] + '                 ' + (en ? '; music calls per interrupt * 256, 0 = no music' : '; Musikaufrufe je Interrupt * 256, 0 = keine Musik'), 'x_song  !byte ' + x[3], 'x_init  jmp ' + hx(x[5] | x[6] << 8), 'x_play  jmp ' + hx(x[8] | x[9] << 8), 'x_nzp   !byte ' + x[10],
    'x_nc    !byte ' + x[11] + '                ' + (en ? '; coordinates per step' : '; Koordinaten je Schritt'), 'x_nb    !byte ' + x[12] + '                 ' + (en ? '; control bytes per step' : '; Steuerbytes je Schritt'), 'x_zp                            ' + (en ? '; zero page used by the music' : '; benutzte Zeropage der Musik'), xb(13, 77), 'hch0                            ' + (en ? '; 16 Huffman trees of 15 nodes: target for bit 0' : '; 16 Huffman-Baeume zu 15 Knoten: Ziel bei Bit 0'), xb(77, 317, 15), 'hch1                            ' + (en ? '; target for bit 1, 240 and up = finished level' : '; Ziel bei Bit 1, ab 240 = fertige Stufe'), xb(317, 557, 15), 'x_dbl   !byte ' + x[557] + '                 ' + (en ? '; 0 = one figure, 1 = centre, 2 = twice, 3 = mirrored' : '; 0 = eine Figur, 1 = Mitte, 2 = doppelt, 3 = gespiegelt'), 'x_rev   !word ' + hx(x[558] | x[559] << 8), 'x_mc    !byte ' + x[560], 'x_mn    !byte ' + x[561], 'x_ml    !byte ' + x.subarray(562, 565).join(), 'x_mh    !byte ' + x.subarray(565, 568).join()].join('\n');
  return src.replace(/;  C64-MOCAP/, () => ';  ' + ascii(name) + '\n;  C64-MOCAP').replace(/;@EXT@[^]*;@EXTEND@/, () => ext).replace(/;@JOIN@[^]*;@JOINEND@/, m => e.join ? joinHead(e, en, by) : m).replace(';@DATA@', () => d.join('\n'));
}

// ---------- Vorschau: dieselben Daten, dieselbe Rechnung wie auf dem C64 ----------
class Sim {
  constructor(e) { this.e = e; const L = this.L = layout(e.kind, e.np); this.NC = L.nc; this.FB = L.fb; this.pos = [];
    const p = new Int16Array(this.NC), sg = v => v > 127 ? v - 256 : v; this.lv = Array.from(e.cfg.subarray(8, 24), sg); this.sg = sg;
    e.parts.forEach(q => { for (let c = 0; c < this.NC; c++) { const b = e.cfg[q.pose + c]; p[c] = c % L.nc1 > 31 && e.kind === 'poly' ? sg(b) : b; } q.p0 = this.pos.length; this.pos.push(p.slice());
      for (let i = 0; i < q.steps; i++) { for (let c = 0; c < this.NC; c++) p[c] += this.lv[this.code(q.s0 + i, c)]; this.pos.push(p.slice()); } }); }
  code(i, c) { const { nc1, fb1 } = this.L, q = (c / nc1) | 0, r = c % nc1, b = this.e.stream[i * this.FB + q * fb1 + (r >> 1)]; return r & 1 ? b & 15 : b >> 4; }
  // Join: welcher Eintrag der Ablaufliste läuft gerade? m > 0: Übergang zu diesem Eintrag, Schritt m von of
  entry(tick) { const { plan, ticks } = this.e.join, k = this.e.k; tick = ((Math.floor(tick) % ticks) + ticks) % ticks; let a = 0, b = plan.length - 1; while (a < b) { const m = (a + b + 1) >> 1; if (plan[m].at <= tick) a = m; else b = m - 1; }
    const q = plan[a]; tick -= q.at; if (tick < q.len) return { n: q.n, clip: q.clip, rep: q.rep, i: a, tick }; const to = plan[(a + 1) % plan.length]; tick -= q.len; return tick < q.next * k ? { n: to.n, clip: to.clip, rep: to.rep, i: a, tick, from: q.clip, of: q.next } : { n: to.n, clip: to.clip, rep: to.rep, i: a, tick: 0 }; }
  // Übergang von Bewegung a zu b in m Schritten, gerechnet wie auf dem C64
  morph(a, b, m) { const key = a + ',' + b + ',' + m, C = this.cache = this.cache || {}; if (C[key]) return C[key]; const A = this.e.parts[a], B = this.e.parts[b], p = Array.from(this.pos[A.p0 + A.steps]), z = this.pos[B.p0], L = this.e.join.levels, pos = [], code = [];
    for (let r = m; r > 0; r--) { pos.push(p.slice()); const w = GLIDE[r], q = p.map((v, c) => { const d = z[c] - v, x = Math.min(31, Math.abs(d) * w + 128 >> 8); return L[d < 0 ? x + 32 : x]; }); code.push(q); q.forEach((l, c) => { p[c] += this.lv[l]; }); } return C[key] = { pos, code }; }
  at(tick) { const k = this.e.k; let q = this.e.parts[0]; if (this.e.join) { const a = this.entry(tick); q = this.e.parts[a.clip]; tick = a.tick;
      if (a.of) { const M = this.morph(a.from, a.clip, a.of), j = Math.floor(tick / k), ph = tick % k, F = this.e.parts[a.from]; return { v: M.pos[j].map((v, c) => v + (ph ? this.sg(this.e.cfg[24 + ph*16 + M.code[j][c]]) : 0)), i: a.of - j <= a.of >> 1 ? q.s0 : F.s0 + F.steps - 1 }; } }
    const tot = q.steps * k; tick = ((Math.floor(tick) % tot) + tot) % tot; const j = Math.floor(tick / k), i = q.s0 + j, ph = tick % k, v = [];
    for (let c = 0; c < this.NC; c++) v.push(this.pos[q.p0 + j][c] + (ph ? this.sg(this.e.cfg[24 + ph*16 + this.code(i, c)]) : 0)); return { v, i }; }
  // Stil der Figur in diesem Augenblick, siehe styleOf
  style(tick) { const e = this.e; return e.join ? e.join.scene.list[e.join.scene.map[this.entry(tick).n]].st : e.cfg[4] | e.cfg[7] << 3; }
  model(p, st) { const k = p + ',' + st, C = this.mc = this.mc || {}, M = this.e.models || {}; return C[k] = C[k] || { ...(M[family(st)] || this.e.data)[p], fast: st & 7, low: !!(st & 16) }; }
  // Flächen je Person, hinterste zuerst
  figures(tick, st = this.style(tick)) { const { v, i } = this.at(tick), out = []; for (let p = this.e.np - 1; p >= 0; p--) { const at = i * this.FB + p * 23 + 20; out.push(Poly.faces(v.slice(p * 40, p * 40 + 40), this.e.stream.subarray(at, at + 3), this.model(p, st))); } return out; }
  // Gelenke des Strichmännchens aus den Punkten des Körpers, wie im Player: die Beckenmitte liegt zwischen den Hüften
  dots(v, p) { const q = v.slice(p * 40, p * 40 + 32), pts = []; for (let j = 0; j < NJ; j++) { const n = j > 8 ? j - 1 : j; pts.push(j === 8 ? [q[16] + q[18] >> 1, q[17] + q[19] >> 1] : [q[n*2], q[n*2+1]]); } return pts; }
  // Eckpunkte aller Figuren, die im Ablauf vorkommen (Einheit: 2 Pixel), für Ränder und Spiegelbild
  outline(t) { const e = this.e, S = e.join ? [...new Set(e.join.scene.list.map(l => l.st))] : [this.style(t)], out = []; for (const st of S) if ((st & 7) > 5) { const { v } = this.at(t), R = e.big ? e.headR : 4; for (let p = 0; p < e.np; p++) this.dots(v, p).forEach(([x, y], j) => { if (y > e.clip - 2) return; const r = j ? 4 : R + 1; out.push([[x - r >> 1, y - r >> 1], [x + r + 1 >> 1, y + r + 1 >> 1]]); }); } else for (const F of this.figures(t, st)) for (const [q] of F) out.push(q.map(([x, y]) => [x, Math.min(e.clip >> 1, st & 16 ? y * 2 : y)])); return out; }
  // Videozeit <-> Tick
  tickOf(sec, t) { const m = this.e.map.find(q => q.sec === sec); if (!m) return -1; return Math.max(0, Math.min((m.n - 1) * this.e.k, (t - m.t0) * PAL)) + m.i0 * this.e.k; }
  // malt in Uint8Array 256x192: Bones 0/1, Low Poly Farbcode 0-3
  draw(buf, tick) {
    if (this.e.kind === 'bones') { const { v } = this.at(tick); buf.fill(0); for (let p = 0; p < this.e.np; p++) { const pts = []; for (let j = 0; j < NJ; j++) pts.push([v[p*34 + j*2], v[p*34 + j*2+1]]); if (this.e.cfg[215]) pts[0] = [pts[0][0], pts[0][1] & ~1]; draw(buf, pts, this.e.cfg[4] ? this.e.headR : 0, this.e.plus); } if (this.e.cfg[215]) for (let y = 1; y < 192; y += 2) buf.fill(0, y * 256, y * 256 + 256); arrange(buf, this.mode(tick)); return; }
    const st = this.style(tick), scan = st >> 3 & 1, low = st >> 4;
    if ((st & 7) > 5) { const { v } = this.at(tick); buf.fill(0); for (let p = 0; p < this.e.np; p++) draw(buf, this.dots(v, p), this.e.big ? this.e.headR : 0, (st & 7) === 7, Math.min(188, this.e.clip - 2)); if (scan) for (let y = 1; y < 192; y += 2) buf.fill(0, y * 256, y * 256 + 256); arrange(buf, this.mode(tick)); return; }
    this.pb = this.pb || new Uint8Array(128 * 96); this.figures(tick, st).forEach((F, n) => Poly.raster(F, this.pb, n > 0, this.e.clip >> 1 + low));
    const pt = patterns(this.e.theme); buf.fill(0); // scan: jede zweite Zeile bleibt frei; low: halbe Höhe, vier Zeilen je Rechenzeile
    for (let y = 0; y < 192; y += scan + 1) for (let x = 0; x < 128; x++) { const s = this.pb[(y >> 1 + low) * 128 + x]; if (s) { const c = pt[s-1][scan || low ? y >> 1 & 1 : y & 1] >> (6 - (x & 3) * 2) & 3; buf[y*256 + x*2] = buf[y*256 + x*2+1] = c; } }
    arrange(buf, this.mode(tick)); }
  mode(tick) { const e = this.e; return e.join ? e.half ? e.join.scene.list[e.join.scene.map[this.entry(tick).n]].dbl : 0 : e.dbl; }
}
// zeichnet in Uint8Array 256x192
// end: Schnittkante, was darunter liegt, fehlt; der Schnitt entsteht wie auf dem C64 durch Halbieren
function draw(buf, pts, big, plus, end = 255) {
  const px = (x, y) => { if (x >= 0 && x < 256 && y >= 0 && y < 192) buf[y*256+x] = 1; };
  for (const [a, b] of plus ? PLUS : BONES) {
    let [x0, y0] = pts[a], [x1, y1] = pts[b]; if (y0 > end) { if (y1 > end) continue; [x0, y0, x1, y1] = [x1, y1, x0, y0]; }
    if (y1 > end) { let x = x0, y = y0; for (let i = 0; i < 7; i++) { const mx = x + x1 >> 1, my = y + y1 >> 1; if (my <= end) { x = mx; y = my; } else { x1 = mx; y1 = my; } } x1 = x; y1 = y; }
    if (y1 < y0) { [x0, x1] = [x1, x0]; [y0, y1] = [y1, y0]; }
    let d = Math.abs(x1 - x0), h = y1 - y0;
    if (d <= 2*h || !d) { const w = d > h ? 5 : 3, sx = x1 < x0 ? -1 : 1; let e = d ? h >> 1 : h, x = x0 - (w >> 1);
      for (let y = y0; y <= y1; y++) { for (let i = 0; i < w; i++) px(x + i, y); if (!h) break; e -= d || 1; while (e < 0) { e += h; x += sx; } }
    } else { if (x1 < x0) { [x0, x1] = [x1, x0]; [y0, y1] = [y1, y0]; } const sy = y1 < y0 ? -1 : 1; let e = d >> 1, y = y0;
      for (let x = x0; x <= x1; x++) { px(x, y-1); px(x, y); px(x, y+1); e -= h; if (e < 0) { e += d; y += sy; } } }
  }
  const dot = [0x38,0x7c,0xfe,0xfe,0xfe,0x7c,0x38];
  for (let j = big ? 1 : 0; j < NJ; j++) { if (plus && j === 8) continue; const [x, y] = pts[j]; if (y > end) continue; for (let r = 0; r < 7; r++) for (let b = 0; b < 7; b++) if (dot[r] & (0x80 >> b)) px(x - 3 + b, y - 3 + r); }
  if (big) for (let y = -big; y <= big; y++) for (let x = -big; x <= big; x++) if (x*x + y*y <= big*big + big) px(pts[0][0] + x, pts[0][1] + y);
}
// Bühne: Hintergrund, Lichter und Texte wie auf dem C64, ein Schritt je Bild (50 je Sekunde)
const FIELD = [66, 90, 106, 123, 138, 154, 170, 187, 202, 218], SPOT = { x: [40,130,220,10,170,90,240,66], y: [160,86,150,190,144,128,96,75], c: [1,7,3,13,15,14,10,15], v: [2,1,3,2,1,2,1,0] }, GLINT = [1,7,3,13,1,14,10,15];
class Stage {
  constructor(e) { this.e = e; const x = e.join.texts, s = this.s = e.join.scene; this.n = 0; this.t = { a: 255, i: x.tf.n - 1 }; this.b = { a: 255, i: x.bf.n - 1 }; this.tk = s.ph; this.rnd = 0x5a; this.cur = [0,0,0,0]; this.aim = [0,0,0,0]; this.hue = 0; this.pst = 16; this.pfa = 0; this.ga = 255; this.gi = 0; this.sx = SPOT.x.slice(); this.sc = SPOT.c.slice(); this.shape = 1; this.on = null; this.ext = 0; this.V = 0;
    const y0 = this.y0 = x.top ? 2 : 1, y1 = this.y1 = x.low ? 23 : 25; this.rows = new Array(25).fill(e.cfg[0] & 15); this.row = y0; this.ri = 0; this.rf = 0; this.fc = e.cfg[0] & 15; this.pal = [0, e.cfg[2], e.cfg[3], 0]; this.y1 = y1; }
  // Effekte eines neuen Eintrags: wie szene im Player
  change(l, id) { const B = this.e.join.scene, plan = l.plan && l.plan.join(), poly = this.e.kind === 'poly'; this.knob = l.knob; this.on = id; this.s = { ...B, ...l, sm: l.fl & 4 ? B.sm : 0 }; this.ga = 255; this.gi = l.grid.length - 1; if (!(l.fl & 2)) { this.hue = 0; this.pst = 16; } this.ri = poly ? l.fig.length - 3 : 0; this.rf = poly ? l.fs - 1 : 0; this.row = poly ? this.y1 : this.y0; this.ext = 0;
    const neu = poly && l.st !== (this.st ?? B.list[B.map[0]].st); this.st = l.st; if (!(l.fl & 8) || neu) { this.fc = l.col[0] & 15; this.pal = [0, l.col[1], l.col[2], 0];  this.ext = this.y1; }
    this.tube = l.pace ? new Objects.Tube(this.s, B.tube) : null; if (l.pace) { this.hue = l.col[0] & (poly && !l.knob ? 7 : 15); this.pst = 16; } if (plan !== this.plan) { this.sx = SPOT.x.slice(); this.sc = SPOT.c.slice(); this.load = 3; this.fly = l.plan && l.plan[0] ? new Objects.Flight(l.plan, B.first, B.low) : null; } this.plan = plan; }
  // hit: Schlag der Musik (nur wenn der C64 die dritte Stimme abhört)
  // lv: Höhe der drei Balken (alle Stimmen des SIDs), n: Eintrag im Ablauf
  step(hit, lv, n = 0) { const e = this.e, x = e.join.texts, B = e.join.scene; if (this.on !== B.map[n]) this.change(B.list[B.map[n]], B.map[n]); const s = this.s, run = (q, f) => { if (!f.m) return; q.a += f.inc; if (q.a > 255) { q.a -= 256; q.i = (q.i + 1) % f.n; } }; this.n++; run(this.t, x.tf); run(this.b, x.bf);
    let trig = false; if (B.all) { if (s.tk) trig = !!hit; else { this.tk += s.inc; if (this.tk > 65535) { this.tk -= 65536; trig = true; } } }
    if (trig) { if (s.fl & 2) { this.pfa = (this.pfa + 4) % 24; this.pst = 0; } }
    if (s.fl & 2 && this.pst < 16) { if (!(this.pst & 3)) this.hue = PULSE[this.pfa + (this.pst >> 2)]; this.pst++; }
    if (s.fl & 16) { this.ga += s.gs; if (this.ga > 255) { this.ga -= 256; this.gi = (this.gi + 1) % s.grid.length; } }
    if (s.fl & 32) this.cur.fill(0), this.aim.fill(0); else if (!(s.fl & 1)) for (let i = 0; i < 3; i++) { this.aim[i] = 0; if (this.cur[i]) this.cur[i]--; } else if (s.voices && lv) for (let i = 0; i < 3; i++) this.cur[i] = lv[i] > this.cur[i] ? Math.min(lv[i], this.cur[i] + 6) : Math.max(lv[i], this.cur[i] - 2); else for (let i = 2; i >= 0; i--) { if (trig) { this.rnd = this.rnd << 1 ^ (this.rnd & 128 ? 0x11d : 0); let h = this.rnd & 15; if (h > 13) h -= 7; h += 7; if (h >= this.cur[i]) this.aim[i] = h; } if (this.aim[i]) { this.cur[i] = Math.min(this.aim[i], this.cur[i] + 2); if (this.cur[i] >= this.aim[i]) this.aim[i] = 0; } else if (this.cur[i]) this.cur[i]--; }
    if (s.fl & 8) { if (e.kind === 'poly') { if (trig && ++this.rf >= s.fs) { this.rf = 0; this.ri = (this.ri + 3) % s.fig.length; this.row = this.y0; this.pal = [0, s.fig[this.ri], s.fig[this.ri+1], 0]; } if (this.row < this.y1) this.rows[this.row++] = s.fig[this.ri+2]; }
      else for (let k = 0; k < 2; k++) { this.rows[this.row] = s.fig[this.ri]; this.ri = (this.ri + 1) % s.fig.length; if (++this.row >= this.y1) { this.rf = (this.rf + s.fs) % s.fig.length; this.ri = this.rf; this.row = this.y0; } } }
    if (!(s.fl & 8) && this.ext) for (let k = 0; k < 2 && this.ext; k++) { if (--this.ext < this.y0) this.ext = 0; else this.rows[this.ext] = this.fc; }
    if (this.tube) this.tube.step();
    if (s.sm && this.fly) return this.fly.step(trig); if (s.sm && this.load) { this.load--; return; }
    if (s.sm) for (let i = 7; i >= 0; i--) if (s.sm >> i & 1) { if (i === 7) { this.shape = 1 + (this.n >> 3 & 1); continue; } this.sx[i] += SPOT.v[i]; if (this.sx[i] >= 360) this.sx[i] = 0; } if (s.sm) { const i = this.n & 7; if (i < 7 && s.sm >> i & 1) this.sc[i] = GLINT[(i * 16 + this.n & 255) >> 4 & 7]; } }
  // fig: Figur aus Sim.draw (256x192), put(x, y, Farbe) auf 320x200
  paint(fig, put) { const e = this.e, x = e.join.texts, s = this.s, tr = x.top && x.tf.m === 2, br = x.low && x.bf.m === 2;
    for (let y = 0; y < 200; y++) { const l = 51 + y; let c = s.all & 50 && l > 65 && l < 237 ? this.hue : x.top ? 0 : this.hue; if (s.all & 50 && (l === 66 && x.top || (l === 235 || l === 236) && x.low)) c = 0; else if (l >= 235 && x.low && s.fl & 50) c = 0; else if (l < 254) { if (s.fl & 16 && l >= 66) { let f = 9; while (FIELD[f] > l) f--; c = s.flow[f] === 255 ? 0 : s.grid[(this.gi + s.flow[f]) % s.grid.length]; } } if (c) for (let q = 0; q < 320; q++) put(q, y, c); }
    const things = () => {
    if (s.sm && this.fly) { const S = Objects.shapes(s.fly.kind); for (const q of this.fly.list) for (let r = 0; r < 21; r++) for (let w = 0; w < 24; w++) if (S[q.f * 64 + r * 3 + (w >> 3)] & 128 >> (w & 7)) { const X = q.x - 24 + w, Y = q.y - 50 + r; if (X >= 0 && X < 320 && Y < 200) put(X, Y, q.c); } }
    else if (s.sm && !this.load) for (let i = 7; i >= 0; i--) if (s.sm >> i & 1) for (let r = 0; r < 21; r++) for (let q = 0; q < 24; q++) if (BALLS[(i === 7 ? this.shape : 0) * 64 + r * 3 + (q >> 3)] & 128 >> (q & 7)) { const X = this.sx[i] - 24 + q, Y = SPOT.y[i] - 50 + r; if (X >= 0 && X < 320) put(X, Y, this.sc[i]); }
    };
    if (!this.tube) things(); else { const T = this.tube, F = T.F; for (let r = F.a; r <= F.b; r++) for (let c = 0; c < 40; c++) { const v = T.cells[r * 40 + c] & (e.kind === 'poly' && !this.knob ? 7 : 15); for (let y = 0; y < 8; y++) for (let q = 0; q < 8; q++) put(c * 8 + q, r * 8 + y, v); } }
    const poly = e.kind === 'poly' && !this.knob; for (let y = 0; y < 192; y++) { const r = y + 8 >> 3; if (tr && r < 2 || br && r > 22) continue; const rc = this.rows[r] & (poly ? 7 : 15); for (let q = 8; q < 248; q++) { const c = fig[y * 256 + q]; if (c) put(q + 32, y + 8, this.tube ? poly && c < 3 ? this.pal[c] : this.hue : poly ? c === 3 ? rc : this.pal[c] : rc); } }
    if (this.tube) things();
    for (let i = 0; i < 3; i++) for (let l = 1; l <= 20; l++) if (l <= this.cur[i]) { const Y = (23 - l) * 8, c = LED(l); for (const X of [i * 8, 312 - i * 8]) for (let r = 0; r < 7; r++) for (let q = 1; q < 7; q++) put(X + q, Y + r, c); }
    const glyph = (g, x0, y0, w, col) => { for (let r = 0; r < 8; r++) { const b = x.font[g*8+r]; for (let q = 0; q < 8; q++) if (b & 128 >> q) for (let i = 0; i < w; i++) { const X = x0 + q*w + i; if (X >= 0 && X < 320) { const c = typeof col === 'number' ? col : col(X >> 3); put(X, y0 + r*2, c); put(X, y0 + r*2 + 1, c); } } } };
    const black = y0 => { for (let y = y0; y < y0 + 16; y++) for (let q = 0; q < 320; q++) put(q, y, 0); }, paintCol = (q, f, base) => f.m === 2 ? c => f.tab[q.i + c] : f.m ? f.tab[q.i] : base;
    if (x.top) { if (tr) black(0); const N = x.sw.length, i = this.n % (2 * N), at = x.sw[i < N ? i : 2 * N - 1 - i] - x.pad, w = x.wide ? 2 : 1, col = paintCol(this.t, x.tf, e.join.top.color); x.ti.forEach((g, q) => glyph(g, at + q * 8 * w, 0, w, col)); }
    if (x.low) { if (br) black(184); const p = this.n * e.join.bottom.speed - 384, col = paintCol(this.b, x.bf, e.join.bottom.color); for (let c = Math.max(0, Math.floor(p / 16)); c * 16 - p < 320; c++) glyph(x.bi[c % x.bi.length], c * 16 - p, 184, 2, col); } }
}
const api = { settle, styles, FIG, LINES, tplName, layout, PAL, JOINTS, BONES, space, topMax, plain, Stage, scene, look, MAXCLIPS, MAXORDER, make, buildTrack, encode, buildPRG, buildASM, Sim, setLook, analyse, jumpLift, KIND, half, dbls };
if (typeof module !== 'undefined') module.exports = api; else root.Core = api;
})(typeof window !== 'undefined' ? window : globalThis);
