// Join-Arbeitsdatei (.mocapjoin): Bewegungen, Ablauf, alle Einstellungen, Musik und Zeichensatz in einer Datei (JSON)
(function (root) {
'use strict';
const Sid = root.Sid || require('./sid.js'), Motion = root.Motion || require('./data.js');
const to64 = b => { let s = ''; for (let i = 0; i < b.length; i += 8192) s += String.fromCharCode(...b.subarray(i, i + 8192)); return btoa(s); }, from64 = t => Uint8Array.from(atob(t), c => c.charCodeAt(0));
// p: { clips: [{ name, m }], order: [[Nummer der Bewegung, Wiederholungen, eigene Effekte oder null]], set, colors, grads, sexes, sid: { name, bytes, song } | null, font: { name, chars } | null }
const pack = p => JSON.stringify({ app: 'C64-MOCAP', type: 'join', version: 1, order: p.order, set: p.set, colors: p.colors, grads: p.grads, sexes: p.sexes, sid: p.sid ? { name: p.sid.name, song: p.sid.song, data: to64(p.sid.bytes) } : null, font: p.font || null, clips: p.clips.map(c => ({ name: c.name, motion: JSON.parse(Motion.pack(c.m)) })) });
function unpack(text) {
  let j; try { j = JSON.parse(text); } catch { throw Sid.fail('badproject'); }
  if (!j || j.app !== 'C64-MOCAP' || j.type !== 'join') throw Sid.fail('badproject'); if (j.version !== 1) throw Sid.fail('newdata');
  try {
    const clips = j.clips.map(c => ({ name: String(c.name || '').slice(0, 80), m: Motion.unpack(JSON.stringify(c.motion)) })); if (clips.some(c => c.m.np !== clips[0].m.np)) throw 0;
    const order = j.order.map(([c, n, own]) => { if (!clips[c]) throw 0; return [c, Math.max(1, Math.min(255, n | 0)), own && typeof own === 'object' ? own : null]; }), obj = o => o && typeof o === 'object' ? o : {};
    return { clips, order, set: obj(j.set), colors: obj(j.colors), grads: obj(j.grads), sexes: Array.isArray(j.sexes) ? j.sexes : [], sid: j.sid ? { name: String(j.sid.name || ''), song: j.sid.song | 0 || 1, bytes: from64(j.sid.data) } : null, font: j.font && j.font.chars ? { name: String(j.font.name || '').slice(0, 80), chars: j.font.chars } : null };
  } catch { throw Sid.fail('badproject'); }
}
const api = { pack, unpack };
if (typeof module !== 'undefined') module.exports = api; else root.Project = api;
})(typeof window !== 'undefined' ? window : globalThis);
