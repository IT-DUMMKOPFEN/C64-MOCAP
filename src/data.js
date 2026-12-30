// Bewegungsdaten als Datei (.mocap): nur die erkannten Punkte, kein Video, keine Bilder.
// JSON mit gepackten Zahlen: je Messung Zeit, 33 Punkte (x, y, z, Sichtbarkeit) und 33 Raumpunkte (x, y, z), 16 Bit je Wert in 1/10000
(function (root) {
'use strict';
const Sid = root.Sid || require('./sid.js'), N = 231, NONE = -32768, Q = 10000;
const to64 = a => { const b = new Uint8Array(a.length * 2), d = new DataView(b.buffer); a.forEach((v, i) => d.setInt16(i * 2, v, true)); let s = ''; for (let i = 0; i < b.length; i += 8192) s += String.fromCharCode(...b.subarray(i, i + 8192)); return btoa(s); };
const from64 = t => { const s = atob(t), b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i); const d = new DataView(b.buffer), a = new Int16Array(b.length >> 1); for (let i = 0; i < a.length; i++) a[i] = d.getInt16(i * 2, true); return a; };
const q16 = v => Math.max(-32767, Math.min(32767, Math.round(v * Q)));
// m: { name, aspect, np, sections: [{ start, end, people: [[{ t, lm, w }, ...], ...] }] }
function pack(m) {
  return JSON.stringify({ app: 'C64-MOCAP', type: 'motion', version: 1, name: m.name, aspect: +m.aspect.toFixed(6), people: m.np, ...(m.part && m.part !== 'auto' ? { part: m.part } : {}), sections: m.sections.map(s => ({ start: +s.start.toFixed(4), end: +s.end.toFixed(4), people: s.people.map(S => {
    const a = new Int16Array(S.length * N); S.forEach((q, i) => { if (!q.lm) return a.fill(NONE, i * N, i * N + N); for (let k = 0; k < 132; k++) a[i*N+k] = q16(q.lm[k]); for (let k = 0; k < 99; k++) a[i*N+132+k] = q16(q.w[k]); });
    return { t: S.map(q => +q.t.toFixed(4)), data: to64(a) }; }) })) });
}
function unpack(text) {
  let j; try { j = JSON.parse(text); } catch { throw Sid.fail('baddata'); }
  if (!j || j.app !== 'C64-MOCAP' || j.type !== 'motion') throw Sid.fail('baddata'); if (j.version !== 1) throw Sid.fail('newdata');
  try {
    const np = j.people, sections = j.sections.map(s => { if (!(s.end > s.start) || s.people.length !== np) throw 0;
      return { start: +s.start, end: +s.end, people: s.people.map(p => { const a = from64(p.data); if (a.length !== p.t.length * N) throw 0;
        return p.t.map((t, i) => { if (!isFinite(t)) throw 0; const at = i * N; return a[at] === NONE ? { t, lm: null, w: null } : { t, lm: Float32Array.from(a.subarray(at, at + 132), v => v / Q), w: Float32Array.from(a.subarray(at + 132, at + N), v => v / Q) }; }); }) }; });
    if (![1, 2, 3].includes(np) || !sections.length || !(j.aspect > .1 && j.aspect < 10)) throw 0;
    const part = ['whole', 'knee', 'hip', 'bust'].includes(j.part) ? j.part : 'auto';
    return { part, name: String(j.name || '').slice(0, 80), aspect: +j.aspect, np, sections, seconds: sections.reduce((a, s) => a + s.end - s.start, 0) };
  } catch { throw Sid.fail('baddata'); }
}
const api = { pack, unpack };
if (typeof module !== 'undefined') module.exports = api; else root.Motion = api;
})(typeof window !== 'undefined' ? window : globalThis);
