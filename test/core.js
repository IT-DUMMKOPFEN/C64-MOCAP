// Prüft den Kern ohne Oberfläche: Umrechnung, PRG, Quelltext in beiden Sprachen, SID-Verschiebung, Texte
const fs = require('fs'), path = require('path'), cp = require('child_process'), R = path.join(__dirname, '..'), A = path.join(R, 'src');
const Poly = require(A + '/poly.js'), Sid = require(A + '/sid.js'), Core = require(A + '/core.js'), I = require(A + '/i18n.js'), { person } = require('./demo.js');
let bad = 0; const ok = (c, t) => { console.log((c ? 'ok      ' : 'FEHLER  ') + t); if (!c) bad++; };
const T = {}; for (const n of ['bones', 'poly', 'bonesn', 'polyn']) T[n] = new Uint8Array(fs.readFileSync(A + '/c64/' + n + '.bin'));
const raw = new Uint8Array(fs.readFileSync(R + '/examples/demo.sid')), sid = Sid.analyse(raw, 1, { minutes: 1 }); ok(sid.marks && sid.marks.length > 20, 'SID verschiebbar, ' + sid.marks.length + ' Stellen');
const out = process.argv[2] || fs.mkdtempSync(require('os').tmpdir() + '/mocap'); fs.mkdirSync(out, { recursive: true });
let acme = true; try { cp.execSync('acme --version', { stdio: 'ignore' }); } catch { acme = false; console.log('ACME fehlt: Quelltext wird nicht übersetzt'); }
for (const [name, np, o] of [['bones', 1, { kind: 'bones' }], ['bones3', 3, { kind: 'bones', sid }], ['poly', 1, { kind: 'poly', fast: 0, sid }], ['poly2', 2, { kind: 'poly', fast: 1 }], ['box2', 2, { kind: 'poly', fast: 2, sid }], ['rand', 2, { kind: 'poly', fast: 0, size: .8, walk: true }]]) {
  const S = [...Array(np).keys()].flatMap(p => person(16, p, { per: p, cx: o.walk ? t => .5 + (p ? 1 : -1) * (.2 + .25 * Math.sin(t)) : .5 + (p - (np - 1) / 2) * .22 })), tn = Core.tplName(o.kind, np);
  const q = { np, sections: [{ start: 0, end: 16 }], aspect: 16 / 9, smooth: .045, follow: true, level: true, flat: true, bigHead: true, sexes: ['w', 'm', 'w'], sex: 'w', theme: 'grau', color: 1, size: 1, tpl: T[tn].length, ...o };
  const { trk, enc } = Core.make(S, q), prg = Core.buildPRG(T[tn], enc); fs.writeFileSync(out + '/' + name + '.prg', prg); ok(enc.rms < 1.5 && trk.jumps >= 1, name + ': ' + prg.length + ' Bytes, Abweichung ' + enc.rms.toFixed(2) + ', Sprünge ' + trk.jumps);
  for (const lang of ['de', 'en']) { const a = Core.buildASM(fs.readFileSync(A + '/c64/' + tn + (lang === 'en' ? '.en' : '') + '.asm', 'utf8'), enc, name, lang), f = out + '/' + name + '.' + lang + '.asm'; fs.writeFileSync(f, a);
    if (lang === 'en') ok(!/[;].*\b(der|und|je|fuer|Bewegung|Schritte)\b/.test(a), name + ': englischer Quelltext ohne deutsche Kommentare');
    if (acme) { cp.execSync(`acme -f cbm -o "${out}/x.prg" "${f}"`); ok(Buffer.compare(fs.readFileSync(out + '/x.prg'), Buffer.from(prg)) === 0, name + ': Quelltext (' + lang + ') ergibt genau das PRG'); } }
}
try { Core.make(person(900, 0).slice(0, 25 * 900), { np: 1, kind: 'poly', fast: 0, sections: [{ start: 0, end: 900 }], aspect: 16 / 9, smooth: .045, level: true, flat: true, sexes: ['m'], sex: 'm', theme: 'grau', size: 1, tpl: T.poly.length }); ok(false, 'zu lange Szene wird abgelehnt'); } catch (e) { ok(e.key === 'long', 'zu lange Szene wird abgelehnt: ' + I.make('de')('e_' + e.key, e.vars)); }
// Texte: jeder benutzte Schlüssel ist vorhanden, jede Fassung vollständig
const used = new Set(), src = ['ui.js', 'main.js', 'index.html', 'core.js', 'sid.js'].map(f => fs.readFileSync(A + '/' + f, 'utf8')).join('\n');
for (const m of src.matchAll(/data-[ita]="(\w+)"/g)) used.add(m[1]); for (const m of src.matchAll(/\bt\('(\w+)'/g)) used.add(m[1]); for (const m of src.matchAll(/\bfail\('(\w+)'/g)) used.add('e_' + m[1]);
const miss = [...used].filter(k => !I.T[k] && !k.endsWith('_') && k !== 'c'); ok(!miss.length, used.size + ' Texte benutzt, fehlend: ' + (miss.join(', ') || 'keine'));
ok(Object.values(I.T).every(v => v.length === 2 && v[0] && v[1]), Object.keys(I.T).length + ' Texte in beiden Sprachen');
const heads = f => fs.readFileSync(A + '/manual/' + f + '.md', 'utf8').split('\n').filter(l => /^#/.test(l)).map(l => l.match(/^#+/)[0]).join(); ok(heads('de') === heads('en'), 'Anleitung in beiden Sprachen gleich gegliedert');
process.exit(bad ? 1 : 0);
