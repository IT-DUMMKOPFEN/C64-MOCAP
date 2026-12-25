// SID-Dateien lesen, im Speicher verschieben und als Vorschau hören. Läuft im Worker und in Node.
// Verschieben: Das Stück wird in einem 6510-Simulator gespielt. Zu jedem Byte wird mitgeführt, woher es stammt.
// Wird daraus das High-Byte einer Adresse im Stück, muss das Ursprungsbyte mitwandern. Danach folgt die Probe:
// Original und verschobene Fassung müssen genau dieselben Werte in den SID schreiben.
(function (root) {
'use strict';
const CLK = 985248, FRAME = 50.1246, HOME = 0xfff0, PCREL = -1;
// Fehler tragen einen Schlüssel, die Oberfläche übersetzt ihn (i18n.js, e_...)
const fail = (key, vars) => Object.assign(new Error(key + (vars ? ' ' + JSON.stringify(vars) : '')), { key, vars });
const latin = b => { let s = ''; for (const c of b) { if (!c) break; s += String.fromCharCode(c); } return s.trim(); };
function parse(b) {
  const w = i => b[i] << 8 | b[i+1], id = String.fromCharCode(...b.slice(0, 4));
  if (b.length < 0x7e || (id !== 'PSID' && id !== 'RSID')) throw fail('nosid');
  const off = w(6), ver = w(4); let load = w(8), init = w(10), play = w(12), at = off;
  if (!load) { load = b[at] | b[at+1] << 8; at += 2; }
  const image = b.slice(at, at + 65536 - load), flags = ver >= 2 ? w(0x76) : 0;
  if (id === 'RSID' || !play) throw fail('rsid');
  if (ver >= 2 && flags & 1) throw fail('mus');
  if (ver >= 3 && b[0x7a]) throw fail('multisid');
  if (image.length < 3) throw fail('sidempty');
  return { name: latin(b.slice(0x16, 0x36)), author: latin(b.slice(0x36, 0x56)), released: latin(b.slice(0x56, 0x76)), songs: Math.max(1, w(14)), start: Math.max(1, w(16)), speed: (w(18) << 16 | w(20)) >>> 0,
    load, init: init || load, play, image, ntsc: (flags >> 2 & 3) === 2, model: (flags >> 4 & 3) === 2 ? 8580 : 6581 };
}
// Adressart je Opcode: 0 impl 1 imm 2 zp 3 zpx 4 zpy 5 abs 6 abx 7 aby 8 izx 9 izy 10 rel 11 ind 12 akku
const MODE = (() => { const m = new Uint8Array(256); for (let o = 0; o < 256; o++) { const c = o & 0x1f; let r;
  switch (c) { case 0: r = o === 0x20 ? 5 : o < 0x80 ? 0 : 1; break; case 2: r = o >= 0x80 ? 1 : 0; break; case 1: case 3: r = 8; break; case 4: case 5: case 6: case 7: r = 2; break; case 8: r = 0; break; case 0x0a: r = o < 0x80 ? 12 : 0; break; case 9: case 0xb: r = 1; break;
    case 0xc: r = o === 0x6c ? 11 : 5; break; case 0xd: case 0xe: case 0xf: r = 5; break; case 0x10: r = 10; break; case 0x11: case 0x13: r = 9; break; case 0x12: r = 0; break; case 0x14: case 0x15: r = 3; break;
    case 0x16: case 0x17: r = (o & 0xc0) === 0x80 ? 4 : 3; break; case 0x18: case 0x1a: r = 0; break; case 0x19: case 0x1b: r = 7; break; case 0x1c: case 0x1d: r = 6; break; default: r = (o & 0xc0) === 0x80 ? 7 : 6; }
  m[o] = r; } return m; })();
const LEN = [1,2,2,2,2,3,3,3,2,2,2,3,1];
const CYC = [7,6,2,8,3,3,5,5,3,2,2,2,4,4,6,6,2,5,2,8,4,4,6,6,2,4,2,7,4,4,7,7,6,6,2,8,3,3,5,5,4,2,2,2,4,4,6,6,2,5,2,8,4,4,6,6,2,4,2,7,4,4,7,7,6,6,2,8,3,3,5,5,3,2,2,2,3,4,6,6,2,5,2,8,4,4,6,6,2,4,2,7,4,4,7,7,6,6,2,8,3,3,5,5,4,2,2,2,5,4,6,6,2,5,2,8,4,4,6,6,2,4,2,7,4,4,7,7,
  2,6,2,6,3,3,3,3,2,2,2,2,4,4,4,4,2,6,2,6,4,4,4,4,2,5,2,5,5,5,5,5,2,6,2,6,3,3,3,3,2,2,2,2,4,4,4,4,2,5,2,5,4,4,4,4,2,4,2,4,4,4,4,4,2,6,2,8,3,3,5,5,2,2,2,2,4,4,6,6,2,5,2,8,4,4,6,6,2,4,2,7,4,4,7,7,2,6,2,8,3,3,5,5,2,2,2,2,4,4,6,6,2,5,2,8,4,4,6,6,2,4,2,7,4,4,7,7];
const RD = 1, WR = 2, EX = 4;
class Cpu {
  constructor(lo, hi) { this.m = new Uint8Array(65536); this.p = new Int32Array(65536); this.use = new Uint8Array(65536); this.lo = lo; this.hi = hi; // Bereich des Stücks
    this.need1 = new Set(); this.need0 = new Set(); this.sets = []; this.memo = new Map(); this.log = null; this.cyc = 0; this.rnd = 1; this.cli = new Set(); this.a = this.x = this.y = 0; this.pa = this.px = this.py = 0; this.s = 0xff; this.sid = new Uint8Array(32); this.timer = 0; this.vic = false; }
  union(a, b) { if (!a || a === b) return b; if (!b) return a; if (a < 0 || b < 0) return 0; const k = a * 4294967296 + b; let r = this.memo.get(k); if (r === undefined) { const u = [...new Set([...this.list(a), ...this.list(b)])]; if (u.length > 5) r = 0; else { r = 65537 + this.sets.length; this.sets.push(u); } if (this.memo.size > 2e5) this.memo.clear(); this.memo.set(k, r); } return r; }
  list(i) { return i < 1 ? [] : i <= 65536 ? [i - 1] : this.sets[i - 65537]; }
  addr(p, ea) { if (p === PCREL) return; if (ea >= this.lo && ea < this.hi) this.need1.add(p); else if (p) this.need0.add(p); }
  rd(a) { this.use[a] |= RD; if (a >= 0xd000 && a < 0xe000) { if (a === 0xd012) return (this.cyc / 63 | 0) & 255; if ((a & 0xfc00) === 0xd400) { if ((a & 31) >= 27 && (a & 31) < 29) { this.rnd = (this.rnd * 1103515245 + 12345) & 0x7fffffff; return this.rnd >> 16 & 255; } return 0; } if (a === 0xd011) return 0x1b; if (a >= 0xdc00) return a & 1 ? 0xff : this.cyc & 255; return 0; } return this.m[a]; }
  wr(a, v, p) { this.use[a] |= WR; if (a >= 0xd000 && a < 0xe000) { if ((a & 0xfc00) === 0xd400) { if (p > 0) this.need0.add(p); const r = a & 0x3ff; if (r < 32) this.sid[r] = v; if (this.log) this.log(r, v); } else if (a === 0xdc04) this.timer = this.timer & 0xff00 | v; else if (a === 0xdc05) this.timer = this.timer & 255 | v << 8; else if (a === 0xdd0d && v & 128 && v & 31) this.nmi = true; else if (a >= 0xd011 && a < 0xd01b) this.vic = true; return; } this.m[a] = v; this.p[a] = p; }
  // Unterprogramm bis zum RTS ausführen; false = Zeit überschritten oder ausgebrochen
  call(pc, a, limit) {
    const m = this.m, P = this.p; this.s = 0xff; let s = 0xff, x = a, y = a, px = 0, py = 0, pa = 0, N = 0, Z = 0, C = 0, V = 0, D = 0, I = 4; const c0 = this.cyc, push = (v, p) => { m[0x100 + s] = v; P[0x100 + s] = p; s = s - 1 & 255; };
    push(HOME - 1 >> 8, PCREL); push(HOME - 1 & 255, PCREL); let low = s;
    for (;;) {
      if (pc === HOME) { this.x = x; this.y = y; this.spent = this.cyc - c0; this.depth = 0xff - low; return true; }
      if (this.cyc - c0 > limit) { this.why = 'lang'; return false; }
      if (pc < 0x200 && pc >= 0x100 || pc >= 0xd000 || !this.loaded(pc)) { this.why = 'rom'; this.at = pc; return false; }
      const o = m[pc], md = MODE[o], u = this.use; u[pc] |= EX; let ea = 0, v = 0, pv = 0, hp = 0; this.cur = pc; this.cyc += CYC[o]; const b1 = m[pc+1 & 0xffff], b2 = m[pc+2 & 0xffff], pc0 = pc; pc += LEN[md];
      switch (md) {
        case 1: v = b1; pv = P[pc0+1]; break; case 2: ea = b1; break; case 3: ea = b1 + x & 255; break; case 4: ea = b1 + y & 255; break;
        case 5: ea = b1 | b2 << 8; this.addr(P[pc0+2], ea); break; case 6: ea = (b1 | b2 << 8) + x & 0xffff; this.addr(P[pc0+2], ea); break; case 7: ea = (b1 | b2 << 8) + y & 0xffff; this.addr(P[pc0+2], ea); break;
        case 8: { const z = b1 + x & 255, z1 = z + 1 & 255; ea = m[z] | m[z1] << 8; u[z] |= RD; u[z1] |= RD; this.addr(P[z1], ea); break; }
        case 9: { const z1 = b1 + 1 & 255; ea = (m[b1] | m[z1] << 8) + y & 0xffff; u[b1] |= RD; u[z1] |= RD; this.addr(P[z1], ea); break; }
        case 11: { const q = b1 | b2 << 8, q1 = q & 0xff00 | q + 1 & 255; this.addr(P[pc0+2], q); u[q] |= RD; u[q1] |= RD; ea = m[q] | m[q1] << 8; this.addr(P[q1], ea); break; } }
      const load = () => { if (md !== 1) { v = this.rd(ea); pv = ea >= 0xd000 && ea < 0xe000 ? 0 : P[ea]; } }, nz = r => { N = r & 128; Z = r === 0 ? 1 : 0; };
      const adc = w => { if (D) { let l = (a & 15) + (w & 15) + C; if (l > 9) l += 6; let h = (a >> 4) + (w >> 4) + (l > 15 ? 1 : 0); Z = (a + w + C & 255) === 0 ? 1 : 0; N = h << 4 & 128; V = ~(a ^ w) & (a ^ h << 4) & 128; if (h > 9) h += 6; C = h > 15 ? 1 : 0; a = h << 4 & 0xf0 | l & 15; return; } const r = a + w + C; V = ~(a ^ w) & (a ^ r) & 128; C = r > 255 ? 1 : 0; a = r & 255; nz(a); };
      const sbc = w => { if (D) { const r = a - w - (1 - C); let l = (a & 15) - (w & 15) - (1 - C), h = (a >> 4) - (w >> 4); if (l < 0) { l -= 6; h--; } if (h < 0) h -= 6; nz(r & 255); V = (a ^ w) & (a ^ r) & 128; C = r >= 0 ? 1 : 0; a = h << 4 & 0xf0 | l & 15; } else adc(w ^ 255); };
      const cmp = (r, w) => { const d = r - w; C = d >= 0 ? 1 : 0; nz(d & 255); }, br = c => { if (c) { pc = pc + (b1 < 128 ? b1 : b1 - 256) & 0xffff; this.cyc++; } };
      if (o === 0xea) { /* NOP */ }
      else if ((o & 3) === 1) { const k = o >> 5; // ORA AND EOR ADC STA LDA CMP SBC
        if (k === 4) { if (md !== 1) this.wr(ea, a, pa); } else { load(); switch (k) { case 0: a |= v; pa = v === 0 ? pa : a === v ? pv : 0; nz(a); break; case 1: a &= v; pa = v === 255 ? pa : 0; nz(a); break; case 2: a ^= v; pa = 0; nz(a); break; case 3: adc(v); pa = this.union(pa, pv); break; case 5: a = v; pa = pv; nz(a); break; case 6: cmp(a, v); break; default: sbc(v); } } }
      else switch (o) {
        case 0x4c: case 0x6c: pc = ea; break;
        case 0x20: push(pc - 1 >> 8, PCREL); push(pc - 1 & 255, PCREL); pc = ea; break;
        case 0x60: { const l = m[0x100 + (s = s + 1 & 255)], h = m[0x100 + (s = s + 1 & 255)]; pc = (l | h << 8) + 1 & 0xffff; if (pc !== HOME) this.addr(P[0x100 + s], pc); break; }
        case 0x40: { s = s + 1 & 255; const f = m[0x100 + s], l = m[0x100 + (s = s + 1 & 255)], h = m[0x100 + (s = s + 1 & 255)]; N = f & 128; V = f & 64; D = f & 8; I = f & 4; if (!I) this.open = true; Z = f >> 1 & 1; C = f & 1; pc = l | h << 8; this.addr(P[0x100 + s], pc); break; }
        case 0x00: this.why = 'brk'; this.at = pc0; return false;
        case 0x10: br(!N); break; case 0x30: br(N); break; case 0x50: br(!V); break; case 0x70: br(V); break; case 0x90: br(!C); break; case 0xb0: br(C); break; case 0xd0: br(!Z); break; case 0xf0: br(Z); break;
        case 0x18: C = 0; break; case 0x38: C = 1; break; case 0x58: this.cli.add(pc0); I = 0; break; case 0x78: I = 4; break; case 0xb8: V = 0; break; case 0xd8: D = 0; break; case 0xf8: D = 1; break;
        case 0x48: push(a, pa); break; case 0x08: push((N ? 128 : 0) | (V ? 64 : 0) | 0x30 | (D ? 8 : 0) | I | (Z ? 2 : 0) | C, 0); break;
        case 0x68: s = s + 1 & 255; a = m[0x100 + s]; pa = P[0x100 + s]; nz(a); break; case 0x28: { s = s + 1 & 255; const f = m[0x100 + s]; N = f & 128; V = f & 64; D = f & 8; I = f & 4; if (!I) this.open = true; Z = f >> 1 & 1; C = f & 1; break; }
        case 0xaa: x = a; px = pa; nz(x); break; case 0xa8: y = a; py = pa; nz(y); break; case 0x8a: a = x; pa = px; nz(a); break; case 0x98: a = y; pa = py; nz(a); break; case 0xba: x = s; px = 0; nz(x); break; case 0x9a: s = x; break;
        case 0xe8: x = x + 1 & 255; nz(x); break; case 0xca: x = x - 1 & 255; nz(x); break; case 0xc8: y = y + 1 & 255; nz(y); break; case 0x88: y = y - 1 & 255; nz(y); break;
        case 0xa2: case 0xa6: case 0xb6: case 0xae: case 0xbe: load(); x = v; px = pv; nz(x); break; case 0xa0: case 0xa4: case 0xb4: case 0xac: case 0xbc: load(); y = v; py = pv; nz(y); break;
        case 0x86: case 0x96: case 0x8e: this.wr(ea, x, px); break; case 0x84: case 0x94: case 0x8c: this.wr(ea, y, py); break;
        case 0xe0: case 0xe4: case 0xec: load(); cmp(x, v); break; case 0xc0: case 0xc4: case 0xcc: load(); cmp(y, v); break;
        case 0x24: case 0x2c: load(); N = v & 128; V = v & 64; Z = (a & v) === 0 ? 1 : 0; break;
        case 0x0a: C = a >> 7; a = a << 1 & 255; pa = 0; nz(a); break; case 0x4a: C = a & 1; a >>= 1; pa = 0; nz(a); break; case 0x2a: { const c = C; C = a >> 7; a = a << 1 & 255 | c; pa = 0; nz(a); break; } case 0x6a: { const c = C; C = a & 1; a = a >> 1 | c << 7; pa = 0; nz(a); break; }
        case 0x0b: case 0x2b: a &= v; pa = 0; nz(a); C = a >> 7; break; case 0x4b: a &= v; pa = 0; C = a & 1; a >>= 1; nz(a); break; case 0x6b: { a &= v; pa = 0; a = a >> 1 | C << 7; nz(a); C = a >> 6 & 1; V = (a >> 6 ^ a >> 5) & 1; break; }
        case 0xcb: { const d = (a & x) - v; C = d >= 0 ? 1 : 0; x = d & 255; px = 0; nz(x); break; } case 0xeb: sbc(v); break; case 0xab: a = x = v; pa = px = pv; nz(a); break;
        case 0x8b: case 0xbb: case 0x93: case 0x9b: case 0x9c: case 0x9e: case 0x9f: this.why = 'op'; this.at = pc0; return false;
        default: {
          if ((o & 0x1f) === 0x12 || o === 0x02 || o === 0x22 || o === 0x42 || o === 0x62) { this.why = 'op'; this.at = pc0; return false; }
          const k = o >> 5, t = o & 3;
          if (t === 2 || t === 3) { if (md === 0 || md === 1) break; // NOP-Varianten
            if (t === 3 && k === 4) { this.wr(ea, a & x, 0); break; } if (t === 3 && k === 5) { load(); a = x = v; pa = px = pv; nz(a); break; }
            load(); let r, q = 0; switch (k) { case 0: C = v >> 7; r = v << 1 & 255; break; case 1: r = v << 1 & 255 | C; C = v >> 7; break; case 2: C = v & 1; r = v >> 1; break; case 3: r = v >> 1 | C << 7; C = v & 1; break; case 6: r = v - 1 & 255; q = pv; break; default: r = v + 1 & 255; q = pv; }
            this.wr(ea, r, q); nz(r); if (t === 3) switch (k) { case 0: a |= r; pa = 0; nz(a); break; case 1: a &= r; pa = 0; nz(a); break; case 2: a ^= r; pa = 0; nz(a); break; case 3: adc(r); pa = 0; break; case 6: cmp(a, r); break; default: sbc(r); } }
          // Rest: NOP mit Operand
        } }
      if (s < low) low = s;
    }
  }
  loaded(pc) { return pc >= this.lo && pc < this.hi || (this.use[pc] & WR) !== 0; }
}
const hex = v => '$' + v.toString(16).padStart(4, '0');
// Spielt img (Bereich lo..) ab; log bekommt eine Prüfsumme je Aufruf
function play(img, lo, init, playA, song, calls, budget, ref) {
  const c = new Cpu(lo, lo + img.length), sums = new Uint32Array(calls), now = () => typeof performance !== 'undefined' ? performance.now() : Date.now(), T = now(); if (ref) c.m.fill(0x02); c.m.fill(0, 0, 0x400); c.m.set(img, lo); for (let i = 0; i < img.length; i++) c.p[lo + i] = lo + i + 1;
  let h = 7; c.log = (r, v) => { h = Math.imul(h ^ (r << 8 | v), 16777619) + (h >>> 15) | 0; };
  if (!c.call(init, song, 20e6)) return { c, fail: c.why }; c.initUse = c.use.slice(); let max = 0, sum = 0, n = 0; const h0 = h, regs = new Uint8Array(calls * 25); let depth = c.depth, changed = false, near = 0;
  for (; n < calls; n++) { if ((n & 255) === 0 && !ref && now() - T > budget) break; c.cyc = 0; h = 7; if (!c.call(playA, 0, 60000)) return { c, fail: c.why, n }; if (c.spent > max) max = c.spent; sum += c.spent; if (c.depth > depth) depth = c.depth; sums[n] = h; regs.set(c.sid.subarray(0, 25), n * 25); if (n && !changed) for (let q = 0; q < 25; q++) if (regs[q] !== regs[n*25+q]) changed = true;
    if (ref && ref.sums[n] !== h >>> 0) { near++; // Manche Stücke lesen kurz über ihre Tonhöhentabelle hinaus. Vereinzelte Abweichungen in Tonhöhe/Pulsbreite sind unhörbar.
      for (let q = 0; q < 25; q++) if (regs[n*25+q] !== ref.regs[n*25+q] && (q > 20 || q % 7 > 3)) return { c, bad: n }; if (near > calls * .004 + 3) return { c, bad: n }; } }
  if (ref && h0 !== ref.h0) return { c, bad: -1 };
  return { c, sums, regs, h0, n, max, near, avg: sum / Math.max(1, n), depth, silent: !changed };
}
function analyse(b, song, o = {}) {
  const f = parse(b); song = Math.max(1, Math.min(f.songs, song || f.start));
  let lo = f.load, img = f.image, r, hz = f.ntsc ? 60 : FRAME; const cia = f.speed >>> Math.min(31, song - 1) & 1, budget = o.budget || 7000;
  for (let pass = 0; pass < 2; pass++) { // 1. Durchgang: benutzter Speicher, 2.: Verschiebestellen
    r = play(img, lo, f.init, f.play, song - 1, pass ? Math.ceil((o.minutes || 10) * 60 * hz) : 3000, pass ? budget : 2500);
    if (r.fail) throw fail(r.fail);
    if (cia) hz = CLK / ((r.c.timer || 0x4025) + 1);
    let a = lo, e = lo + img.length; for (let i = 0x200; i < 0xd000; i++) if (r.c.use[i] & WR) { if (i < a) a = i; if (i >= e) e = i + 1; }
    for (let i = 0x120; i < 0x1a0; i++) if (r.c.use[i] & WR) throw fail('stackdata');
    for (let i = 0xe000; i < HOME; i++) if (r.c.use[i] & WR && (i < a || i >= e)) throw fail('bitmap', { a: hex(i) });
    if (a === lo && e === lo + img.length) { if (pass) break; continue; }
    if (e - a - img.length > 6144) throw fail('far', { a: hex(a), b: hex(e - 1) });
    const g = new Uint8Array(e - a); g.set(img, lo - a); lo = a; img = g; if (pass === 1) r = play(img, lo, f.init, f.play, song - 1, r.n, 1e9);
  }
  if (r.silent) throw fail('silent', { n: song });
  const perSec = hz; if (perSec > 215) throw fail('rate', { n: Math.round(perSec) });
  const lim = perSec < 62 ? 6000 : 4000; if (r.max > lim * 1.6 || r.avg * perSec > .35 * CLK) throw fail('lang');
  const c = r.c; if (c.nmi) throw fail('nmi'); if (c.vic) throw fail('vic');
  if (r.depth > 90) throw fail('stack');
  const zp = []; for (let i = 2; i < 256; i++) if (c.use[i]) zp.push(i); if (zp.length > 64) throw fail('zp', { n: zp.length });
  for (const p of c.cli) img[p - lo] = 0xea; // CLI würde den Bildaufbau stören
  // Gleichungen lösen: genau eine Quelle je Adresse wandert mit
  const solve = strict => { const X = new Map(), zero = new Set(); for (const i of c.need0) { const l = c.list(i); if (l.length === 1) zero.add(l[0]); }
    const L = [...c.need1].map(i => c.list(i)).filter(l => l.length); for (const l of L) if (l.length === 1 && !(strict && zero.has(l[0]))) X.set(l[0], 1); for (const q of zero) if (!X.has(q)) X.set(q, 0);
    let open = L.filter(l => l.length > 1), go = true; while (open.length) { go = false; open = open.filter(l => { if (l.some(q => X.get(q) === 1)) { for (const q of l) if (!X.has(q)) X.set(q, 0); go = true; return false; } const u = l.filter(q => !X.has(q)); if (!u.length) return false; if (u.length === 1) { X.set(u[0], 1); go = true; return false; } return true; });
      if (!go && open.length) { const u = open[0].filter(q => !X.has(q)), v = q => img[q - lo], pick = u.filter(q => v(q) >= lo >> 8 && v(q) <= lo + img.length - 1 >> 8); X.set((pick.length ? pick : u)[pick.length ? 0 : u.length - 1], 1); } }
    return [...X].filter(e => e[1] && e[0] >= lo && e[0] < lo + img.length).map(e => e[0] - lo).sort((p, q) => p - q); };
  const out = { name: f.name, author: f.author, released: f.released, songs: f.songs, song, base: lo, init: f.init, play: f.play, image: img, zp, hz, model: f.model, max: r.max, avg: r.avg, calls: r.n, seconds: r.n / hz, marks: null, rate: Math.min(255, Math.round(hz / (4 * FRAME) * 256)) };
  for (const strict of [false, true]) { out.marks = solve(strict); let ok = true;
    for (const to of [0x2000 + (lo & 255), 0x5b00 + (lo & 255)]) { const nb = to === lo ? to + 0x700 : to; if (nb + img.length > 0xcf00) continue; const d = nb - lo, t = play(moved(out, nb), nb, f.init + d, f.play + d, song - 1, r.n, 0, r); if (t.fail || t.bad !== undefined) { ok = false; out.why = t.fail || 'Aufruf ' + t.bad; break; } out.near = t.near; }
    if (ok) return out; }
  out.marks = null; return out; // läuft nur an seiner Originaladresse
}
function moved(s, base) { const d = base - s.base; if (d & 255) throw new Error('intern: krumme Adresse'); const g = s.image.slice(); if (d) { if (!s.marks) throw new Error('nicht verschiebbar'); for (const q of s.marks) g[q] = g[q] + (d >> 8) & 255; } return g; }
// Wo liegt die Musik? from = erste freie Adresse, end = Ende des Datenbereichs. Liefert Lage von SID und Bewegung
function place(s, from, end) {
  if (s.marks) { const base = from + ((s.base - from) & 255), data = base + s.image.length; return { base, data, room: end - data }; }
  if (s.base < from || s.base + s.image.length > end) throw fail('fixed', { a: hex(s.base) });
  const after = end - s.base - s.image.length, before = s.base - from; return after >= before ? { base: s.base, data: s.base + s.image.length, room: after } : { base: s.base, data: from, room: before };
}

// ---------- Hörprobe: einfacher SID-Klang ----------
const ATT = [2,8,16,24,38,56,68,80,100,250,500,800,1000,3000,5000,8000];
function render(s, seconds, rate) {
  const c = new Cpu(s.base, s.base + s.image.length), N = Math.floor(seconds * rate), out = new Float32Array(N); c.m.set(s.image, s.base); if (!c.call(s.init, s.song - 1, 20e6)) throw fail('nostart');
  const v = [0,1,2].map(() => ({ ph: 0, env: 0, st: 3, gate: 0, n: 0x7ffff8, nb: 0 })), R = c.sid, step = rate / s.hz, inc = CLK / rate / 16777216; let next = 0, low = 0, band = 0, dc = 0, prev = 0;
  const gates = [[], [], []]; c.log = (r, x) => { if (r === 4 || r === 11 || r === 18) gates[(r - 4) / 7].push(x & 1); };
  for (let i = 0; i < N; i++) {
    if (i >= next) { next += step; gates.forEach(g => g.length = 0); c.cyc = 0; if (!c.call(s.play, 0, 60000)) break; v.forEach((q, k) => { for (const g of gates[k]) { if (g && !q.gate) q.st = 0; if (!g && q.gate) q.st = 2; q.gate = g; } }); }
    let flt = 0, dry = 0;
    for (let k = 0; k < 3; k++) { const q = v[k], r = k * 7, ctl = R[r+4], f = (R[r] | R[r+1] << 8) * inc, src = v[(k + 2) % 3], old = q.ph; q.wrap = false; q.ph += f; if (q.ph >= 1) { q.ph -= 1; q.wrap = true; }
      if (ctl & 8) q.ph = 0; else if (ctl & 2 && src.wrap) q.ph = 0;
      if (ctl & 128) { let t = (q.ph * 32 | 0) - (old * 32 | 0); if (t < 0) t += 32; if (t > 0) for (let z = Math.min(4, (t + 1) >> 1); z > 0; z--) { const b = (q.n >> 22 ^ q.n >> 17) & 1; q.n = (q.n << 1 | b) & 0x7fffff; } }
      const a = R[r+5] >> 4, d = R[r+5] & 15, su = (R[r+6] >> 4) / 15, re = R[r+6] & 15;
      if (q.st === 0) { q.env += 1000 / (ATT[a] * rate); if (q.env >= 1) { q.env = 1; q.st = 1; } } else if (q.st === 1) { if (q.env > su) q.env = Math.max(su, q.env - q.env * 1000 / (ATT[d] * .62 * rate) - 2e-6); } else q.env = Math.max(0, q.env - q.env * 1000 / (ATT[re] * .62 * rate) - 2e-6);
      let w = 4095, any = false; const p12 = q.ph * 4096 | 0; if (ctl & 16) { let t = q.ph; if (ctl & 4) t = (t + (src.ph >= .5 ? .5 : 0)) % 1; w &= (t < .5 ? t * 2 : 2 - t * 2) * 4095 | 0; any = true; } if (ctl & 32) { w &= p12; any = true; } if (ctl & 64) { w &= p12 >= ((R[r+2] | R[r+3] << 8) & 4095) ? 4095 : 0; any = true; } if (ctl & 128) { const n = q.n; w &= (n >> 11 & 0x800) | (n >> 10 & 0x400) | (n >> 7 & 0x200) | (n >> 5 & 0x100) | (n >> 4 & 0x80) | (n >> 1 & 0x40) | (n << 1 & 0x20) | (n << 2 & 0x10); any = true; }
      const o = any ? (w / 2048 - 1) * q.env : 0; if (R[23] >> k & 1) flt += o; else if (!(k === 2 && R[24] & 128)) dry += o; }
    const fc = (R[21] & 7) | R[22] << 3, hz = s.model === 8580 ? 30 + fc * 5.8 : 200 + 11800 * Math.pow(fc / 2047, 2.4), g = Math.min(.95, 2 * Math.sin(Math.PI * Math.min(hz, rate / 6.5) / rate)), damp = 1.4 - (R[23] >> 4) / 15 * 1.05;
    let fo = 0; for (let z = 0; z < 2; z++) { const high = flt - low - damp * band; band += g * .6 * high; low += g * .6 * band; if (z) fo = (R[24] & 16 ? low : 0) + (R[24] & 32 ? band : 0) + (R[24] & 64 ? high : 0); }
    const x = (dry + fo) * (R[24] & 15) / 15 * .17; dc = .996 * (dc + x - prev); prev = x; out[i] = Math.max(-1, Math.min(1, dc)); }
  return out;
}
// ---------- Lichtorgel: alle drei Stimmen mitlesen ----------
// Die Register des SIDs lassen sich nicht lesen. Darum bekommt jeder Befehl der Musik, der Steuerung oder Hüllkurve (Register 4-6 je Stimme) schreibt,
// ein JSR auf eine kleine Zwischenroutine: Sie schreibt in den SID und in eine Kopie im RAM. Die Probe: Beide Fassungen müssen genau dasselbe in den SID schreiben.
const WATCH = r => r < 21 && r % 7 > 3, STORE = { 0x8d: 'sta', 0x9d: 'sta', 0x99: 'sta', 0x8e: 'stx', 0x8c: 'sty' };
function tap(h, to) { const g = new Uint8Array(32 + 7 * h.subs.length); h.subs.forEach(([o, a], i) => { const q = 32 + i * 7, b = to + a - 0xd400; g.set([o, a & 255, a >> 8, o, b & 255, b >> 8 & 255, 0x60], q); }); return g; }
function wire(img, h, to) { const g = img.slice(); for (const [at, i] of h.at) { const q = to + 32 + 7 * i; g[at] = 0x20; g[at+1] = q & 255; g[at+2] = q >> 8; } return g; }
const hooks = (s, calls) => trace(s, calls, false) || trace(s, calls, true);
function trace(s, calls = 9000, first) {
  const start = img => { const c = new Cpu(s.base, s.base + img.length); c.m.set(img, s.base); return c; }, a = start(s.image), pcs = new Set(), ok = c => c.call(s.play, 0, 60000); a.log = r => { if (WATCH(r)) pcs.add(a.cur); };
  if (!a.call(s.init, s.song - 1, 20e6)) return null; if (!first) pcs.clear(); for (let i = 0; i < calls; i++) { a.cyc = 0; if (!ok(a)) return null; } // das Löschen am Anfang braucht keine Kopie
  const h = { subs: [], at: [] }, idx = new Map(); for (const pc of pcs) { const at = pc - s.base, o = s.image[at], ad = s.image[at+1] | s.image[at+2] << 8; if (at < 0 || at + 2 >= s.image.length || !STORE[o] || ad < 0xd3f0 || ad > 0xd41f) return null; const k = o << 16 | ad; if (!idx.has(k)) { idx.set(k, h.subs.length); h.subs.push([o, ad]); } h.at.push([at, idx.get(k)]); }
  if (!h.at.length || h.subs.length > 24) return null;
  const to = s.base > 0x900 ? 0x400 : 0xc800, T = tap(h, to), x = start(wire(s.image, h, to)), y = start(s.image); x.m.set(T, to); for (let i = 0; i < T.length; i++) x.use[to + i] |= WR; let hx = 7, hy = 7; const mix = (v, r, w) => Math.imul(v ^ (r << 8 | w), 16777619) + (v >>> 15) | 0; x.log = (r, v) => { hx = mix(hx, r, v); }; y.log = (r, v) => { hy = mix(hy, r, v); };
  if (!x.call(s.init, s.song - 1, 20e6) || !y.call(s.init, s.song - 1, 20e6)) return null;
  for (let i = 0; i < calls; i++) { x.cyc = y.cyc = 0; if (!ok(x) || !ok(y) || hx !== hy) return null; for (let r = 0; r < 21; r++) if (WATCH(r) && x.m[to + r] !== y.sid[r]) return null; }
  for (let i = 32; i < T.length; i++) if (x.m[to + i] !== T[i]) return null; return h;
}
// Hüllkurve je Stimme, ein Schritt je Bild, gerechnet wie im Player (16 Bit): Anstieg, Abfall und Ausklang je Bild
const STEPUP = ATT.map(t => Math.min(65535, Math.round(65280 / Math.max(1, t / 1000 * FRAME)))), STEPDOWN = ATT.map(t => Math.min(65535, Math.round(65280 / Math.max(1, t * 3 / 1000 * FRAME * .6))));
class Voices { constructor() { this.env = [0, 0, 0]; this.on = [0, 0, 0]; this.up = [0, 0, 0]; }
  step(R) { for (let k = 0; k < 3; k++) { const c = R[k*7+4], ad = R[k*7+5], sr = R[k*7+6], g = c & 1 && c & 0xf0 ? 1 : 0; let e = this.env[k]; if (g && !this.on[k]) this.up[k] = 1; if (!g) this.up[k] = 0; this.on[k] = g;
      if (this.up[k]) { e += STEPUP[ad >> 4]; if (e > 65535) { e = 65535; this.up[k] = 0; } } else { const low = g ? (sr >> 4) * 17 << 8 : 0; if (e >= low) { e -= STEPDOWN[g ? ad & 15 : sr & 15]; if (e < low) e = low; } } this.env[k] = e; } return this.env; } }
const height = e => { const a = e >> 12; return a + (a >> 2) + (a >> 3); }; // 0-19 Segmente
// ---------- Takt: Anschläge der dritten Stimme (so liest sie der C64) und gemessenes Tempo ----------
function beats(s, seconds = 120) {
  const c = new Cpu(s.base, s.base + s.image.length), N = Math.floor(seconds * FRAME), on = new Float32Array(N), v3 = new Uint8Array(N), lv = new Uint8Array(N * 3), V = new Voices(); c.m.set(s.image, s.base); if (!c.call(s.init, s.song - 1, 20e6)) throw fail('nostart');
  const R = c.sid, gate = [0, 0, 0], ev = []; c.log = (r, x) => { if (r === 4 || r === 11 || r === 18) ev.push([(r - 4) / 7, x]); };
  let env = 0, st = 3, old = 0, pause = 0, calls = 0;
  for (let f = 0; f < N; f++) {
    if (st === 0) { env += 255 * 1000 / FRAME / ATT[R[19] >> 4]; if (env >= 255) { env = 255; st = 1; } } else { const su = st === 1 ? (R[20] >> 4) * 17 : 0; if (env > su) env = Math.max(su, env * Math.max(0, 1 - 1000 / FRAME / (ATT[st === 1 ? R[19] & 15 : R[20] & 15] * .62)) - .5); }
    const now = Math.floor(env), d = now - old; old = now; if (pause) pause--; if (d >= 20 && !pause) { v3[f] = 1; pause = 16; } // gleiche Regel wie im Player
    while (calls < (f + 1) * s.hz / FRAME) { calls++; ev.length = 0; c.cyc = 0; if (!c.call(s.play, 0, 60000)) return { v3, hits: 0, bpm: 120, phase: 0 };
      for (const [k, x] of ev) { const g = x & 1; if (g && !gate[k]) { on[f] += x & 128 ? 2 : 1; if (k === 2) st = 0; } if (!g && gate[k] && k === 2) st = 2; gate[k] = g; } }
    V.step(R).forEach((e, k) => { lv[f*3+k] = height(e); });
  }
  // Musik auf dem C64 läuft in Zeilen: erst die Zeilenlänge aus allen Anschlägen, daraus der Schlag (2, 4, 8 ... Zeilen, nächstes an 120)
  const F = [], all = on.reduce((a, x) => a + x, 0) || 1; for (let f = 0; f < N; f++) if (on[f]) F.push([f, on[f]]);
  const fit = r => { let x = 0, y = 0; for (const [f, w] of F) { const a = 2 * Math.PI * f / r; x += w * Math.cos(a); y += w * Math.sin(a); } return Math.hypot(x, y) / all; };
  let top = 0; const fits = []; for (let r = 2.5; r <= 13; r *= 1.0002) { const q = fit(r); fits.push([r, q]); if (q > top) top = q; }
  let row = fits.filter(q => q[1] > .9 * top).pop() || [6]; for (const q of fits) if (Math.abs(q[0] / row[0] - 1) < .01 && q[1] > row[1]) row = q; row = row[0];
  let best = { score: -1, P: FRAME / 2, at: 0 };
  for (let m = 1; m <= 32; m *= 2) { const P = row * m; if (P < 16 || P > 50) continue; const n = Math.ceil(P), H = new Float32Array(n + 2); for (const [f, w] of F) H[Math.floor(f % P)] += w;
    for (let i = 0; i < n; i++) { const q = (H[i] + .5 * H[(i + 1) % n] + .5 * H[(i + n - 1) % n]) / all * Math.exp(-.5 * (Math.log2(P / 25) / .45) ** 2); if (q > best.score) best = { score: q, P, at: i }; } }
  return { v3, lv, hits: v3.reduce((a, x) => a + x, 0) / seconds * 60, bpm: 60 * FRAME / best.P, phase: best.at, P: best.P };
}
const api = { Cpu, beats, hooks, tap, wire, Voices, height, STEPUP, STEPDOWN, fail, parse, analyse, moved, place, render, hex };
if (typeof module !== 'undefined') module.exports = api; else root.Sid = api;
})(typeof window !== 'undefined' ? window : globalThis);
