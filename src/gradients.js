// Farbverläufe und Muster nach Daniel Krajzewicz, "Stretching the c64 Palette" (Dilettante Habits, 2017), CC BY 4.0
// http://www.krajzewicz.de/blog/stretching-the-c64-palette.php - Farbfolgen aus den Abbildungen ausgelesen, 13 Verläufe in 8 Mustern
(function (root) {
'use strict';
const RAMPS = [['grey', 'bcf'], ['red', '2af'], ['blue', '6ef'], ['gold', '987'], ['grey2', 'bcf1'], ['gold2', '9871'], ['green2', 'b5fd1'], ['blue2', '6efd1'], ['grey3', 'bcf71'], ['mred', '928af71'], ['mblue', '6b4e3d1'], ['mgreen', '9b85fd1'], ['mpurple', '6b4a371']];
const BUMPED = [
  'b0cb0cfff0cb0b',
  '20a20afff0a202',
  '60e60efff0e606',
  '90890877708909',
  'b0cb01fc0f111101fc0cb0b',
  '90890178071111017808909',
  'b05b0df501ddf0d1111101ddf0df505b0b',
  '60e60dfe01ddf0d1111101ddf0dfe0e606',
  'b0cb07fc0177f07111110177f07fc0cb0b',
  '90290a820faa807fffa017777f071111111017777f07fffa0faa80a8202909',
  '60b60e4b03ee40d333e01dddd30d111111101dddd30d333e03ee40e4b0b606',
  '90b9058b0f5580dfff501ddddf0d111111101ddddf0dfff50f558058b0b909',
  '60b60a4b03aa407333a0177773071111111017777307333a03aa40a4b0b606'];
const num = s => Array.from(s, c => parseInt(c, 16)), rev = a => a.slice().reverse(), both = a => a.concat(rev(a));
const PATTERNS = {
  plain: both,
  split: g => { const l = g.slice(0, -1).flatMap(c => [c, 0]); return [...l, g[g.length-1], ...rev(l)]; },
  scaled: g => { const l = [g[0], ...g.flatMap(c => [0, c, c])]; return l.concat(rev(l).slice(2)); },
  dither2: g => dither(g, 2), dither3: g => dither(g, 3), dither4: g => dither(g, 4),
  half: g => { const l = []; for (let k = 1; k < g.length; k++) l.push(...g.slice(0, k), 0); return [...l, ...both(g), ...rev(l)]; },
  full: g => { const l = [g[0], 0]; for (let k = 1; k < g.length; k++) l.push(...both(g.slice(0, k)), 0); return [...l, ...both(g), ...rev(l)]; },
  bumped: (g, i) => num(BUMPED[i]),
};
function dither(g, n) { const l = []; let prev = 0; for (const c of g) { for (let k = 1; k <= n; k++) for (let j = 0; j < n; j++) l.push(j < k ? c : prev); prev = c; } while (!l[0]) l.shift(); return both(l); }
// Ein ganzer Balken, dunkel - hell - dunkel
// map: Ersatzfarben, wenn nicht alle 16 möglich sind. Gleiche Nachbarn fallen vorher zusammen, sonst bliebe das Bild lange einfarbig
const bar = (ramp, pattern, map) => { const i = Math.max(0, RAMPS.findIndex(r => r[0] === ramp)), to = c => map ? map[c] ?? c : c; return (PATTERNS[pattern] || both)(num(RAMPS[i][1]).map(to).filter((c, k, l) => c !== l[k-1]), i).map(to); };
const api = { RAMPS: RAMPS.map(r => r[0]), PATTERNS: Object.keys(PATTERNS), bar };
if (typeof module !== 'undefined') module.exports = api; else root.Gradients = api;
})(typeof window !== 'undefined' ? window : globalThis);
