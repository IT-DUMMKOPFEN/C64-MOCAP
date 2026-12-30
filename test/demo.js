// Künstliche Bewegung (Vorwärtskinematik) für Tests und Beispiele: kein echtes Video, keine echte Person.
// person(sekunden, stil) liefert Messungen im Format der Erkennung: {t, lm: 33 x (x,y,z,sicht) 0..1, w: 33 x (x,y,z) Meter}
const D = Math.PI / 180, rot = ([x, y], a) => [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)];
function pose(t, style = 0, aspect = 16 / 9, cx = .5) {
  const b = t * Math.PI * 2 * .9 + style * .6, s = Math.sin(b), c = Math.cos(b), h = Math.sin(b / 2), P = {}, set = (i, p) => { P[i] = p; }, add = (p, l, a, z = 0) => [p[0] + l * Math.sin(a), p[1] + l * Math.cos(a), p[2] + z];
  const beat = t % 8, jump = beat > 6 && beat < 6.6 ? .32 * Math.sin((beat - 6) / .6 * Math.PI) : 0, sway = .07 * h, bend = 8 + 10 * Math.abs(s);
  // y nach unten, Hüfte im Ursprung; Winkel 0 = nach unten
  const hip = [sway, 0, 0], lean = .1 * h, ch = [hip[0] + lean * .5, -.5, 0], sh = .19, hw = .11;
  set(11, [ch[0] + sh, ch[1] + .03 * s, .02 * c]); set(12, [ch[0] - sh, ch[1] - .03 * s, -.02 * c]); set(23, [hip[0] + hw, 0, 0]); set(24, [hip[0] - hw, 0, 0]);
  const up = style % 2 ? (beat < 4 ? 1 : 0) : (beat > 2 && beat < 6 ? 1 : 0), aL = (up ? 135 + 20 * s : 35 + 25 * s) * D, aR = -(up ? 135 - 20 * s : 35 - 25 * s) * D;
  for (const [S, E, W, a, q] of [[11, 13, 15, aL, 1], [12, 14, 16, aR, -1]]) { set(E, add(P[S], .28, a, -.05)); set(W, add(P[E], .25, a + q * (up ? 25 : -35) * D * (1 + .4 * c), -.1)); for (const [k, l] of [[W + 2, .08], [W + 4, .09], [W + 6, .06]]) set(k, add(P[W], l, a + q * (up ? 25 : -35) * D * (1 + .4 * c), -.1)); }
  for (const [H, K, A, q, f] of [[23, 25, 27, 1, Math.max(0, s)], [24, 26, 28, -1, Math.max(0, -s)]]) { const o = (10 + 6 * f) * D * q; set(K, add(P[H], .42 * Math.cos(bend * D * .5), o, -.12 * f - .04)); set(A, add(P[K], .41, o * .35 - q * 3 * D, .1 * f)); P[A][1] -= .1 * f; const foot = [P[A][0], P[A][1], P[A][2]]; set(A + 2, [foot[0] - q * .01, foot[1] + .05, foot[2] + .05]); set(A + 4, [foot[0] + q * .1, foot[1] + .055, foot[2] - .12]); }
  const hd = [ch[0] + lean * .3 + .02 * s, ch[1] - .27, -.02]; set(0, [hd[0], hd[1] + .02, -.12]);
  [[1, .02], [2, .035], [3, .05], [4, -.02], [5, -.035], [6, -.05]].forEach(([i, x]) => set(i, [hd[0] + x, hd[1] - .02, -.1])); set(7, [hd[0] + .08, hd[1], 0]); set(8, [hd[0] - .08, hd[1], 0]); set(9, [hd[0] + .025, hd[1] + .06, -.1]); set(10, [hd[0] - .025, hd[1] + .06, -.1]);
  const low = Math.max(...[29, 30, 31, 32].map(i => P[i][1])), k = .42, lm = new Float32Array(132), w = new Float32Array(99);
  for (let i = 0; i < 33; i++) { const [x, y, z] = P[i]; lm.set([cx + x * k / aspect, .94 + (y - low - jump) * k, z * k / aspect, .99], i * 4); w.set([x, y, z], i * 3); }
  return { t, lm, w };
}
const person = (sec, style = 0, o = {}) => Array.from({ length: Math.round(sec * 25) }, (_, i) => pose((i + .5) / 25, style, o.aspect, typeof o.cx === 'function' ? o.cx((i + .5) / 25) : o.cx)).map(q => ({ ...q, sec: 0, per: o.per || 0 }));
// Ausschnitt wie von einer näheren Kamera: Bild von der Höhe a bis b, waagerecht um cx. Was darunter liegt, meldet die Erkennung wie echt mit Sichtbarkeit nahe 0
const view = (S, a, b, cx = .5) => S.map(q => { const lm = q.lm.slice(), f = 1 / (b - a); for (let i = 0; i < 33; i++) { lm[i*4] = .5 + (lm[i*4] - cx) * f; lm[i*4+1] = (lm[i*4+1] - a) * f; if (lm[i*4+1] > 1) lm[i*4+3] = .02; } return { ...q, lm }; });
// Untere Körperhälfte verdeckt, z. B. durch einen Tisch
const desk = S => S.map(q => { const lm = q.lm.slice(); for (let i = 25; i < 33; i++) lm[i*4+3] = .1; return { ...q, lm }; });
module.exports = { pose, person, view, desk };
