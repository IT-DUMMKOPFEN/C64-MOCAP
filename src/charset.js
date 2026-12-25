// Eigener Zeichensatz aus einem Bild (z. B. aus C64 DPainter): 8x8 Pixel je Zeichen, von links oben, in der Reihenfolge der C64-Bildschirmcodes
(function (root) {
'use strict';
const Sid = root.Sid || require('./sid.js');
const ascii = c => c === 28 ? 163 : c < 32 ? c + 64 : c; // @ A-Z [ £ ] ↑ ← (hier ^ _), dann Leerzeichen ! " # ... ?
// px: RGBA. Liefert { Zeichencode: 16 Hexziffern }, leere Felder fehlen
function read(px, w, h) {
  const at = (x, y) => { const i = (y * w + x) * 4; return px[i+3] < 128 ? -1 : px[i] << 16 | px[i+1] << 8 | px[i+2]; }; let s = 1; // vergrößert gespeichert?
  for (const q of [4, 3, 2]) { if (w % (8 * q) || h % q) continue; let same = true; for (let y = 0; y < h && same; y++) for (let x = 0; x < w; x++) if (at(x, y) !== at(x - x % q, y - y % q)) { same = false; break; } if (same) { s = q; break; } }
  const W = Math.floor(w / s), H = Math.floor(h / s), cols = W >> 3; if (cols < 1 || (cols * (H >> 3)) < 27) throw Sid.fail('charset');
  const n = new Map(); for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const c = at(x * s, y * s); n.set(c, (n.get(c) || 0) + 1); } const bg = [...n].sort((a, b) => b[1] - a[1])[0][0];
  const far = c => c !== bg && (c < 0 || bg < 0 || Math.abs((c >> 16) - (bg >> 16)) + Math.abs((c >> 8 & 255) - (bg >> 8 & 255)) + Math.abs((c & 255) - (bg & 255)) > 60), out = {};
  for (let c = 0; c < Math.min(64, cols * (H >> 3)); c++) { if (c === 32) continue; let t = '', any = 0; for (let y = 0; y < 8; y++) { let b = 0; for (let x = 0; x < 8; x++) if (far(at(((c % cols) * 8 + x) * s, (Math.floor(c / cols) * 8 + y) * s))) b |= 128 >> x; any |= b; t += b.toString(16).padStart(2, '0'); } if (any) out[ascii(c)] = t; }
  if (Object.keys(out).filter(c => c >= 65 && c <= 90).length < 13) throw Sid.fail('charset'); return out;
}
// aus einer Arbeitsdatei: nur gültige Einträge
const clean = f => { const o = {}; for (const c in f || {}) if (+c >= 33 && +c <= 163 && /^[0-9a-f]{16}$/.test(f[c])) o[+c] = f[c]; return Object.keys(o).length ? o : null; };
const api = { read, clean };
if (typeof module !== 'undefined') module.exports = api; else root.Charset = api;
})(typeof window !== 'undefined' ? window : globalThis);
