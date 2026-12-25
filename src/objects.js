// Fliegende Objekte und Tunnel für Join: Formen, Flugpläne und Karten. Alles wird hier gerechnet, der C64 spielt nur noch ab.
(function (root) {
'use strict';
const KINDS = ['ball', 'dots', 'stars', 'rings', 'hearts', 'discs'], ROUTES = ['down', 'up', 'right', 'left', 'whirlout', 'whirlin', 'hyperout', 'hyperin', 'ne', 'nw', 'se', 'sw'];
const PXF = [0, .3, .5, .8, 1.2, 1.7, 2.3, 3.1, 4.2], TURN = [0, 520, 400, 300, 220, 160, 115, 80, 56]; // Pixel je Bild, Bilder für einen Weg aus der Mitte
// ---------- Formen: 8 Sprites, 0-3 groß, 4-5 mittel, 6 klein, 7 winzig ----------
const sprite = f => { const b = new Uint8Array(64); for (let y = 0; y < 21; y++) for (let x = 0; x < 24; x++) if (f(x, y)) b[y*3 + (x >> 3)] |= 128 >> (x & 7); return b; };
// Fläche: Pixel ist gesetzt, wenn mehr als die Hälfte von 16 Proben innen liegt
const area = inside => (x, y) => { let n = 0; for (let j = 0; j < 4; j++) for (let i = 0; i < 4; i++) if (inside(x - 11.5 + (i - 1.5) / 4, y - 10 + (j - 1.5) / 4)) n++; return n >= 8; };
const star = (R, a) => (x, y) => { const r = Math.hypot(x, y); if (r > R) return false; let t = (Math.atan2(x, -y) - a) / (Math.PI * 2) * 5; t = Math.abs(t - Math.round(t)) * Math.PI * 2 / 5; const k = .42 * R, h = Math.PI / 5, px = r * Math.cos(t), py = r * Math.sin(t), qx = k * Math.cos(h), qy = k * Math.sin(h); return (qx - R) * py - qy * (px - R) >= 0; };
const heart = s => (x, y) => { const u = x / (s * 9), v = -(y - s * 1.2) / (s * 9), q = u * u + v * v - .62; return q * q * q - u * u * v * v * v * 1.35 <= 0; };
// 5¼-Zoll-Diskette: Hülle mit Kerbe, Etikett, Loch und Leseschlitz
const disc = (s, a) => (x, y) => { const c = Math.cos(a), d = Math.sin(a), u = (x * c + y * d) / s, v = (y * c - x * d) / s; if (Math.abs(u) > 8.5 || Math.abs(v) > 8.5) return false; if (u > 7.3 && v > -6 && v < -3.6) return false; const r = Math.hypot(u, v - .3); if (r < 2) return false; if (Math.abs(u) < 1 && v > 3.4 && v < 7.4) return false; return !(v > -7.3 && v < -3.6 && u > -7 && u < 4.6 && (v < -6.4 || v > -4.5 || u < -6.1 || u > 3.7)); };
const edge = f => { const g = area(f); return (x, y) => g(x, y) && !(g(x-1, y) && g(x+1, y) && g(x, y-1) && g(x, y+1) && g(x-1, y-1) && g(x+1, y+1) && g(x-1, y+1) && g(x+1, y-1)); };
const pts = (...P) => (x, y) => P.some(([a, b]) => a === x && b === y);
const deg = Math.PI / 180, SHAPES = {
  dots: [...Array(8)].map(() => pts([11, 10])),
  stars: [...[0, 18, 36, 54].map(a => area(star(11, a * deg))), ...[0, 36].map(a => area(star(8, a * deg))), area(star(5.6, 0)), pts([11,8],[11,9],[9,10],[10,10],[11,10],[12,10],[13,10],[11,11],[11,12])],
  rings: [...[0, 18, 36, 54].map(a => edge(star(11.4, a * deg))), ...[0, 36].map(a => edge(star(8.6, a * deg))), edge(star(6.2, 0)), pts([11,8],[10,10],[12,10],[11,12],[9,10],[13,10])],
  hearts: [.74, .86, 1, 1.13, .52, .66, .42, .28].map(s => area(heart(s))),
  discs: [...[-14, 0, 14, 0].map(a => area(disc(1.08, a * deg))), area(disc(.76, -10 * deg)), area(disc(.76, 10 * deg)), area(disc(.5, 0)), (x, y) => x > 8 && x < 15 && y > 6 && y < 13 && !(x === 11 && y === 9)]
}, made = {};
const shapes = kind => made[kind] || (made[kind] = Uint8Array.from(SHAPES[kind].flatMap(f => Array.from(sprite(f)))));
// ---------- Flugplan: 144 Bytes, siehe fplan im Player ----------
const COL = { dots: [1, 15, 12, 1, 15, 11, 1, 12], stars: [7, 1, 7, 15, 7, 8, 13, 7], rings: [7, 14, 1, 13, 7, 3, 15, 10], hearts: [2, 2, 2, 2, 2, 2, 2, 2], discs: [14, 15, 12, 3, 14, 13, 15, 10] };
const YTOP = 78, bottom = low => low ? 195 : 230; // Bereich für die obere linke Ecke der Sprites
function plan(o, low) {
  const kind = KINDS.includes(o.kind) ? o.kind : 'ball', p = new Uint8Array(144); if (kind === 'ball') { p[3] = 3; return p; }
  const slow = () => { for (let i = 0; i < 8; i++) { const w = (a, b) => (p[a + i] | p[b + i] << 8) << 16 >> 16, x = w(40, 48) >> 1, y = w(64, 72) >> 1; set(80, i, x); set(88, i, x >> 8); set(96, i, x < 0 ? 255 : 0); set(104, i, y); set(112, i, y >> 8); } return p; }; // halbes Tempo für den Schub im Takt
  const set = (at, i, v) => { p[at + i] = v & 255; }, s = Math.max(1, Math.min(8, o.speed || 4)), yb = bottom(low), dots = kind === 'dots', way = ROUTES.includes(o.dir) ? o.dir : 'right'; p[1] = kind === 'hearts' ? 1 : dots ? 2 : 0; p[3] = 8; COL[kind].forEach((c, i) => p[8 + i] = c);
  if (/^(whirl|hyper)/.test(way)) { const inward = way.endsWith('in'), T = TURN[s], vl = Math.round(131072 / T) * (inward ? -1 : 1), va = way.startsWith('whirl') ? Math.round(131072 * 1.2 / T) * (o.spin === 'left' ? -1 : 1) : 0; p[0] = 2; p[2] = (dots ? 2 : 0) | 4 | (inward ? 8 : 0); p[6] = Math.round((YTOP + yb) / 2) - 1;
    for (let i = 0; i < 8; i++) { set(16, i, inward ? 40 + i * 27 : i * 32); set(32, i, i * 97 + 20); set(40, i, vl); set(48, i, vl >> 8); set(64, i, va); set(72, i, va >> 8); } return slow(); }
  const F = dots ? [1, .72, 1.3, .85, 1.15, .64, 1.45, .93] : [1, .85, 1.15, .92, 1.1, .8, 1.2, .97], [dx, dy] = { down: [0, .8], up: [0, -.8], right: [1, 0], left: [-1, 0], ne: [.85, -.55], nw: [-.85, -.55], se: [.85, .55], sw: [-.85, .55] }[way]; p[0] = 1; p[2] = 2 | (dy ? 1 : 0) | (kind === 'hearts' ? 0 : 4);
  for (let i = 0; i < 8; i++) { const vx = Math.round(PXF[s] * F[i] * dx * 512), vy = Math.round(PXF[s] * F[i] * dy * 512), k = i * 3 % 8, q = i * 5 % 8, x = dy ? 30 + k * 37 : i * 46 + 9, a = dy ? 48 + i * 23 : 79 + Math.floor(k * 2.9), b = dy ? 0 : 145 + Math.floor(q * (yb - 147) / 7), ox = dy ? 111 + q * 19 : 184 + (i & 1 ? 31 : -23);
    set(16, i, x); set(24, i, x >> 8); set(32, i, a); set(40, i, vx); set(48, i, vx >> 8); set(56, i, vx < 0 ? 255 : 0); set(64, i, vy); set(72, i, vy >> 8); set(120, i, ox); set(128, i, ox >> 8); set(136, i, dy ? 98 : b - a); }
  return slow();
}
// Entfernung und Winkel mit Logarithmen: r * |cos w| = EXP[log r - LOG[w]]
const EXP = Uint8Array.from({ length: 256 }, (_, i) => i ? Math.round(3 * 2 ** (i / 42)) : 0), LOG = Uint8Array.from({ length: 256 }, (_, i) => Math.min(255, Math.round(-42 * Math.log2(Math.max(1e-9, Math.abs(Math.cos(i * Math.PI / 128)))))));
const GREY = [11, 12, 15, 1];
// Dieselbe Rechnung wie flieg im Player, für die Vorschau
class Flight {
  constructor(p, first, low) { this.p = p; this.first = first; this.yb = bottom(low); this.fx = new Array(8).fill(0); this.fy = new Array(8).fill(0); this.xm = [...p.subarray(16, 24)]; this.xh = [...p.subarray(24, 32)]; this.ym = [...p.subarray(32, 40)]; this.time = this.hb = this.hc = this.bo = 0; this.go = 7; this.show = Array.from({ length: 8 }, () => ({ y: 255, sw: 0 })); this.last = Array.from({ length: 8 }, () => [0, 0]); this.load = p[3]; this.list = []; }
  fresh(x) { this.xm[x] = this.p[2] & 8 ? 255 : 0; this.ym[x] = this.ym[x] + 97 & 255; }
  move(o = 0) { const p = this.p; for (let x = this.go; x >= this.first; x -= 2) { const s16 = (a, b) => (p[a + x] | p[b + x] << 8) << 16 >> 16;
      if (p[0] === 1) { let v = (this.xh[x] << 16 | this.xm[x] << 8 | this.fx[x]) + s16(40 + o, 48 + o); if (v < 0) v += 368 * 256; else if (v >= 368 * 256) v -= 368 * 256; this.fx[x] = v & 255; this.xm[x] = v >> 8 & 255; this.xh[x] = v >> 16; let y = (this.ym[x] << 8 | this.fy[x]) + s16(64 + o, 72 + o); this.fy[x] = y & 255; y >>= 8; if (y < 46) y += 188; else if (y >= 234) y -= 188; this.ym[x] = y; }
      else { const a = (this.ym[x] << 8 | this.fy[x]) + s16(64 + o, 72 + o) & 65535; this.fy[x] = a & 255; this.ym[x] = a >> 8; const l = (this.xm[x] << 8 | this.fx[x]) + s16(40 + o, 48 + o); this.fx[x] = l & 255; this.xm[x] = l >> 8 & 255; if (p[2] & 8 ? this.xm[x] < 24 : l > 65535) this.fresh(x); } } }
  cos(x, w) { const d = this.xm[x] - LOG[w]; return EXP[d < 0 ? 0 : d] * (w + 64 & 128 ? -1 : 1); }
  size(x, y) { const p = this.p, b = this.yb; if (p[0] === 2) return this.xm[x] >> 6; if (!(p[2] & 1)) return 3; return y < 82 || y >= b - 5 ? 0 : y < 87 || y >= b - 10 ? 1 : y < 94 || y >= b - 17 ? 2 : 3; }
  form(x, y) { const g = this.gr = this.size(x, y), a = this.p[1]; if (g < 2) return g ? 6 : 7; const f = a === 1 ? g === 3 ? this.hb : this.hb >> 1 : a === 2 ? x : (this.time >> 2) + x; return g === 3 ? f & 3 : 4 + (f & 1); }
  // Liste der sichtbaren Objekte: { x, y, f: Form, c: Farbe } in Sprite-Koordinaten
  step(trig) { const p = this.p; this.hit = this.hit || trig; if (this.load) { this.load--; return; } this.time = this.time + 1 & 255; if (this.hit) { this.hit = false; this.hb = this.hc = 3; this.bo = 8; } else if (this.hb && !--this.hc) { this.hc = 3; this.hb--; } this.move(); if (p[2] & 4 && this.bo) { this.bo--; this.move(40); }
    const half = d => { d = d << 24 >> 24; return d > 15 || d < -15 ? 0 : d >> 1; }; const lim = y => y < YTOP || y >= this.yb ? 255 : y;
    for (let x = this.go; x >= this.first; x -= 2) { let ax, ay, bx = 0, by = 255;
      if (p[0] === 1) { ax = this.xh[x] << 8 | this.xm[x]; ay = this.ym[x]; if (p[2] & 2) { bx = (ax + (p[120 + x] | p[128 + x] << 8)) % 368; by = ay + p[136 + x]; if (by >= 234) by -= 188; } }
      else { ax = 172 + this.cos(x, this.ym[x]); ay = p[6] + this.cos(x, this.ym[x] - 64 & 255); if (ax < 0 || ax >= 344 || ay < YTOP || ay >= this.yb) { ay = 255; if (!(p[2] & 8)) this.fresh(x); } else if (p[2] & 2) { bx = 344 - ax; by = 2 * p[6] - ay; } }
      let dx = half(ax - this.last[x][0]), dy = half(ay - this.last[x][1]), ex = p[0] === 2 ? -dx : dx, ey = p[0] === 2 ? -dy : dy; this.last[x] = [ax, ay];
      ay = lim(ay); by = lim(by); if (by < ay) { [ax, bx] = [bx, ax]; [ay, by] = [by, ay]; [dx, ex] = [ex, dx]; [dy, ey] = [ey, dy]; } const sw = by === 255 ? 0 : ay < 100 && by >= 144 ? 1 : ay >= 100 && ay < 162 && by >= 204 ? 2 : 0, f = this.form(x, ay), g = sw ? this.form(x, by) : 0, c = p[1] === 1 && this.hb >= 2 ? 10 : p[1] === 2 && p[0] === 2 ? GREY[this.gr] : p[8 + x];
      this.show[x] = { x: ax, y: ay, f, sw, X: bx, Y: by, g, c, dx, dy, ex, ey }; }
    // die anderen Sprites rücken den halben Weg nach
    this.go ^= 1; for (let x = this.go; x >= this.first; x -= 2) { const q = this.show[x]; if (q.y === 255) continue; q.x += q.dx; q.y += q.dy; if (q.sw) { q.X += q.ex; q.Y += q.ey; } }
    this.list = this.show.flatMap(q => q.y === 255 ? [] : q.sw ? [{ x: q.x, y: q.y, f: q.f, c: q.c }, { x: q.X, y: q.Y, f: q.g, c: q.c }] : [{ x: q.x, y: q.y, f: q.f, c: q.c }]); }
}
// ---------- Farbtunnel und Moiré-Ringe (nach TUNNEL.ASM) ----------
// Tiefe je Zeichen aus dem Abstand zur Mitte: Tunnel 12 = innen bis 0 = außen, Moiré 0 = innen, nach außen mehr
const DEEP = [1.67, 3, 4.23, 5.52, 6.97, 8.5, 10.16, 11.88, 13.72, 15.59, 17.68, 19.87], WIDE = [1, 1.93, 3.1, 3.95, 4.93, 6.15, 7.06, 7.92, 8.99, 9.97, 11.02, 12, 13, 13.97, 15.13, 16, 17, 18.02, 18.93, 20.02, 20.98, 22.11, 22.91, 24, 25, 26, 27, 28, 29, 30];
const SPAN = 32; // so viele Farben liest eine Karte höchstens hinter dem Zeiger
// Bereich hinter der Figur: Zeilen a bis b des Bildschirms, Karten zu 40 Bytes je Zeile
const field = (top, low) => { const a = top ? 2 : 0, b = low ? 22 : 24; return { a, b, mid: (a + b) / 2, rows: b - a + 1 }; };
const ring = (d, T) => { let i = 0; while (i < T.length && d > T[i]) i++; return i; };
const deepMap = F => { const m = []; for (let r = F.a; r <= F.b; r++) for (let c = 0; c < 40; c++) m.push(12 - ring(Math.hypot(c - 19.5, 1.08 * (r - F.mid)), DEEP)); return Uint8Array.from(m); };
const wideMap = F => { const m = []; for (let r = F.a; r <= F.b; r++) for (let c = 0; c < 40; c++) m.push(ring(Math.hypot(c - 19.5, 1.6 * (r - F.mid)), WIDE)); return Uint8Array.from(m); };
// Code für den C64: je Tiefe LDA Farbe, dann STA für alle ihre Zellen, am Ende RTS. to: Adresse der Zelle oben links, cols: Tabelle der Farben
const painter = (map, to, cols) => { const o = []; for (let d = 0; d < SPAN; d++) { let first = true; map.forEach((v, i) => { if (v !== d) return; if (first) o.push(0xad, cols + d & 255, cols + d >> 8); first = false; o.push(0x8d, to + i & 255, to + i >> 8); }); } o.push(0x60); return Uint8Array.from(o); };
// 81 Quadrate d*d/8 für d = -40 bis 40, Bahn der Mittelpunkte waagerecht und senkrecht zu 64 Schritten
const SQ = [0, 0, 0, 1, 2, 3, 4, 6, 8, 10, 12, 15, 18, 21, 24, 28, 32, 36, 40, 45, 50, 55, 60, 66, 72, 78, 84, 91, 98, 105, 112, 120, 128, 136, 144, 153, 162, 171, 180, 190, 200];
const CX = [20, 22, 24, 26, 28, 29, 31, 33, 34, 35, 37, 38, 38, 39, 39, 39, 39, 39, 39, 38, 38, 37, 35, 34, 33, 31, 29, 28, 26, 24, 22, 20, 19, 17, 15, 13, 11, 10, 8, 6, 5, 4, 2, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 2, 4, 5, 6, 8, 10, 11, 13, 15, 17, 19];
const swing = F => { const t = new Uint8Array(209); for (let d = -40; d <= 40; d++) t[d + 40] = SQ[Math.abs(d)]; const h = (F.rows - 1) / 2; for (let i = 0; i < 64; i++) { t[81 + i] = CX[i]; t[145 + i] = Math.floor(h + h * Math.sin(i * Math.PI / 32) + .5); } return t; };
// Tempo 1-8: Bilder zwischen zwei Schritten, Farben je Schritt, Schritte der beiden Mittelpunkte
const TPACE = [0, [6, 1], [4, 1], [3, 1], [2, 1], [2, 2], [2, 3], [2, 4], [2, 6]], MPACE = [0, [10, 1, 1, 2], [8, 2, 1, 2], [6, 2, 1, 2], [4, 2, 1, 2], [5, 2, 2, 3], [4, 3, 2, 4], [4, 3, 3, 5], [4, 4, 3, 7]];
// Rechnet wie ttakt, tunnel und moire im Player. cells: Farbe je Zeichen
class Tube {
  constructor(l, F) { this.l = l; this.F = F; this.p = 0; this.n = l.grid.length; this.t = 1; this.w = [0, 0]; this.cells = new Uint8Array(1000); this.map = l.moire ? wideMap(F) : deepMap(F); this.sw = swing(F); this.paint(); }
  step() { const l = this.l; if (--this.t) return; this.t = l.pace[0]; this.p = (this.p + (l.back ? this.n - l.pace[1] % this.n : l.pace[1])) % this.n; this.paint(); }
  paint() { const { F, l, n, map, cells } = this, g = l.grid; if (!l.moire) { for (let r = F.a; r <= F.b; r++) for (let c = 0; c < 40; c++) cells[r * 40 + c] = g[(this.p + map[(r - F.a) * 40 + c]) % n]; return; }
    const T = this.sw, w = this.w = [this.w[0] + l.pace[2] & 63, this.w[1] + l.pace[3] & 63], q = d => T[d + 40], X = Array.from({ length: 40 }, (_, c) => q(c - T[81 + w[0]]) + q(c - T[81 + w[1]]));
    for (let r = 0; r < F.rows; r++) { const Y = q(r - T[145 + w[0]]) + q(r - T[145 + (w[1] + 32 & 63)]); for (let c = 0; c < 40; c++) cells[(r + F.a) * 40 + c] = (X[c] + (Y & 31)) & 16 ? g[(this.p + map[r * 40 + c]) % n] : 0; } }
}
const api = { KINDS, ROUTES, shapes, plan, Flight, EXP, LOG, field, deepMap, wideMap, painter, swing, Tube, SPAN, TPACE, MPACE, bottom, COL };
if (typeof module !== 'undefined') module.exports = api; else root.Objects = api;
})(typeof window !== 'undefined' ? window : globalThis);
