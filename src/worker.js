// Umrechnung im Hintergrund, damit die Oberfläche nie blockiert
importScripts('poly.js', 'sid.js', 'font.js', 'gradients.js', 'rhythm.js', 'objects.js', 'core.js');
let samples = null;
const JOBS = {
  convert: ({ S, o }) => { if (S) samples = S; const { trk, enc } = Core.make(samples, o); return { enc, trk: { map: trk.map, t0: trk.t0, jumps: trk.jumps, seen: trk.seen } }; },
  sid: ({ bytes, song, beat }) => { const sid = Sid.analyse(bytes, song); if (beat) { sid.beat = Sid.beats(sid); sid.hooks = Sid.hooks(sid); } return { sid }; },
  listen: ({ sid, seconds, rate }) => ({ pcm: Sid.render(sid, seconds, rate) }),
};
onmessage = ({ data }) => { try { postMessage({ id: data.id, ...JOBS[data.job](data) }); } catch (e) { postMessage({ id: data.id, err: { key: e.key, vars: e.vars, message: e.message || String(e) } }); } };
