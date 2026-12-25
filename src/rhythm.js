// Takt: findet die Schläge in einer Bewegung und verschiebt die Zeiten der Messungen so, dass sie auf die Schläge der Musik fallen
(function (root) {
'use strict';
const HZ = 50, BODY = [0, 23, 24, 11, 12], LIMB = [0, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28];
const gauss = (a, s) => { const R = Math.ceil(3 * s), n = a.length, o = new Float64Array(n), G = Array.from({ length: R + 1 }, (_, d) => Math.exp(-.5 * (d / s) ** 2)); for (let i = 0; i < n; i++) { let v = 0, w = 0; for (let d = -R; d <= R; d++) if (i + d >= 0 && i + d < n) { const g = G[Math.abs(d)]; v += g * a[i+d]; w += g; } o[i] = v / w; } return o; };
const norm = a => { const n = a.length, m = a.reduce((x, y) => x + y, 0) / n, s = Math.sqrt(a.reduce((x, y) => x + (y - m) ** 2, 0) / n) || 1; return a.map(x => (x - m) / s); };
const diff = a => a.map((_, i) => a[Math.min(a.length - 1, i + 1)] - a[Math.max(0, i - 1)]);
// Eine Koordinate auf ein festes Raster bringen und glätten: die Kamera liefert ungleiche Abstände
function line(S, t0, N, c) { const o = new Float64Array(N); let a = 0; for (let n = 0; n < N; n++) { const t = t0 + n / HZ; while (a < S.length - 2 && S[a+1].t < t) a++; const u = S[a], v = S[a+1], f = Math.max(0, Math.min(1, (t - u.t) / (v.t - u.t || 1))); o[n] = u.lm[c] * (1 - f) + v.lm[c] * f; } return gauss(o, 2); }
// a: wie tief ist der Körper? Beim Tanzen liegt der tiefste Punkt auf dem Schlag. X: Geschwindigkeiten für die Suche nach dem Tempo
function accent(people, t0, t1) {
  const N = Math.max(2, Math.round((t1 - t0) * HZ) + 1), sum = new Float64Array(N), X = []; let cnt = 0;
  for (const P of people) { const S = P.filter(q => q.lm && q.t >= t0 - .001 && q.t <= t1 + .001); if (S.length < 4) continue;
    for (const j of BODY) { const y = line(S, t0, N, j*4 + 1), m = gauss(y, 18), z = norm(y.map((v, i) => v - m[i])); z.forEach((v, i) => sum[i] += v); X.push([norm(diff(y)), 1 / BODY.length]); cnt++; }
    for (const j of LIMB) for (const c of [0, 1]) X.push([norm(diff(line(S, t0, N, j*4 + c))), .5 / LIMB.length]); }
  if (!cnt) return { a: sum, X: [] }; const w = X.reduce((s, x) => s + x[1], 0); X.forEach(x => x[1] /= w); return { a: norm(sum).map(v => Math.max(0, v)), X };
}
// Abstand der Schläge in Rasterschritten: Selbstähnlichkeit, bevorzugt um 0,56 s
function period({ X }) {
  const all = new Float64Array(61); if (!X.length) return { q: 0, l: 0, all }; const n = X[0][0].length, memo = {}, ac = l => memo[l] ?? (memo[l] = X.reduce((s, [b, w]) => { let v = 0; for (let i = 0; i + l < n; i++) v += b[i] * b[i+l]; return s + w * v / (n - l); }, 0)); let best = { q: -9, l: 0 };
  for (let l = 15; l <= Math.min(60, n / 2.5); l++) { const h = 2 * l < .7 * n ? ac(2 * l) : 0, q = (ac(l) + .5 * h + .25 * (4 * l < .7 * n ? ac(4 * l) : h)) * Math.exp(-.5 * (Math.log2(l / 28) / .7) ** 2); all[l] = q; if (q > best.q) best = { q, l }; }
  best.all = all; if (best.l > 15) { const a = ac(best.l - 1), b = ac(best.l), c = ac(best.l + 1), d = a - 2 * b + c; if (d < 0) best.l += Math.max(-.5, Math.min(.5, (a - c) / 2 / d)); }
  return best;
}
// Beste Kette von Schlägen mit ungefähr diesem Abstand
function chain(a, P) {
  const n = a.length, C = new Float64Array(n), from = new Int32Array(n).fill(-1);
  for (let i = 0; i < n; i++) { let b = 0, f = -1; for (let j = Math.max(0, Math.round(i - 1.35 * P)); j <= i - .72 * P; j++) { const q = C[j] - 6 * Math.log((i - j) / P) ** 2; if (q > b) { b = q; f = j; } } C[i] = a[i] + b; from[i] = f; }
  let e = n - 1; for (let i = Math.max(0, Math.floor(n - P)); i < n; i++) if (C[i] > C[e]) e = i; const out = []; while (e >= 0) { out.push(e); e = from[e]; } return out.reverse();
}
// samples wie in Core.buildTrack, P = Sekunden je Schlag der Musik. Liefert neue Messungen, Abschnitte und je Bewegung den Vorlauf bis zum ersten Schlag
// pace: 'auto' = am nächsten am Original, 'fast' = eher schneller, 'slow' = eher ruhiger
function fit(samples, sections, np, P, pace = 'auto') {
  const out = [], secs = [], lead = [], info = [], found = sections.map((s, n) => { const mine = samples.filter(q => (q.sec || 0) === n && q.t >= s.start - .001 && q.t <= s.end + .001), people = Array.from({ length: np }, (_, p) => mine.filter(q => (q.per || 0) === p)), seen = people.map(p => p.filter(q => q.lm)).filter(p => p.length);
    const t0 = Math.max(s.start, Math.min(...seen.map(p => p[0].t))), t1 = Math.min(s.end, Math.max(...seen.map(p => p[p.length-1].t))); if (!seen.length || t1 - t0 < .2) return { mine };
    const a = accent(people, t0, t1); return { mine, t0, t1, a, best: t1 - t0 > 1.2 ? period(a) : { q: 0, l: 0 } }; });
  // Alle Bewegungen zusammen: meist stammen sie vom selben Lied. Hilft dort, wo eine allein kein klares Tempo zeigt.
  const pool = new Float64Array(61); let time = 0; for (const f of found) if (f.best && f.best.all) { const w = f.t1 - f.t0; time += w; f.best.all.forEach((v, l) => pool[l] += v * w); } let top = 15; pool.forEach((v, l) => { if (v > pool[top]) top = l; }); const sure = found.length > 1 && time && pool[top] / time > .08 ? top : 0;
  found.forEach(({ mine, t0, t1, a, best }, n) => { const s = sections[n]; if (!best) { out.push(...mine); secs.push(s); return; } if (sure && best.all && Math.abs(best.l - sure) > 2) { let l = sure; for (let q = Math.max(15, sure - 2); q <= Math.min(60, sure + 2); q++) if (best.all[q] > best.all[l]) l = q; if (best.q < .15 || best.all[l] > .5 * best.q) best = { q: Math.max(.06, best.all[l]), l }; }
    let T = [t0, t1], to = null, first = 0, unit = P, m = 1;
    if (best.q > .05) { let l = best.l; const C = [.25, .5, 1, 2, 4], ra = c => c * P * HZ / l; m = pace === 'fast' ? C.filter(c => ra(c) < 1.06).pop() || .25 : pace === 'slow' ? C.find(c => ra(c) > .94) || 4 : C.reduce((x, c) => Math.abs(Math.log(ra(c))) < Math.abs(Math.log(ra(x))) ? c : x, 1); unit = m * P; const b = chain(a.a, l).map(i => t0 + i / HZ);
      if (b.length > 1) { const r0 = unit / (b[1] - b[0]), r1 = unit / (b[b.length-1] - b[b.length-2]), mid = unit * HZ / l, lim = r => Math.max(mid * .8, Math.min(mid * 1.25, r)); first = (b[0] - t0) * lim(r0); T = [t0, ...b.filter(x => x > t0 + .02 && x < t1 - .02), t1]; const at = x => { const i = b.findIndex(y => Math.abs(y - x) < 1e-6); return i >= 0 ? first + i * unit : null; };
        to = T.map((x, i) => i === 0 ? 0 : i === T.length - 1 ? 0 : at(x)); if (b[0] <= t0 + .02) first = 0; to[to.length-1] = to[to.length-2] + (t1 - T[T.length-2]) * lim(r1); } }
    if (!to) to = [0, t1 - t0]; // kein klarer Takt: Tempo bleibt
    const warp = t => { let i = 0; while (i < T.length - 2 && t > T[i+1]) i++; return to[i] + (t - T[i]) / (T[i+1] - T[i]) * (to[i+1] - to[i]); };
    for (const q of mine) if (q.t >= t0 - .001 && q.t <= t1 + .001) out.push({ ...q, t: warp(q.t) }); secs.push({ ...s, start: 0, end: to[to.length-1], whole: true });
    const c = s.clip || 0; if (lead[c] === undefined) lead[c] = ((first % P) + P) % P; info.push({ sec: n, clip: c, q: best.q, period: best.l / HZ, m, beats: T.length - 2, rate: to[to.length-1] / (t1 - t0) }); });
  return { samples: out, sections: secs, lead, info };
}
const api = { fit, accent, period, chain };
if (typeof module !== 'undefined') module.exports = api; else root.Rhythm = api;
})(typeof window !== 'undefined' ? window : globalThis);
