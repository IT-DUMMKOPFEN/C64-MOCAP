// Low-Poly-Figur: Rig (App-Seite) und Nachbildung der C64-Rechnung (Vorschau)
(function (root) {
'use strict';
// Kopf: glatte, kahle Eiform ohne Haare, bei beiden Modellen gleich gebaut.
// Maße als Anteil der Körpergröße. Ringe: [Mitte t, U-Quelle, a1, a2, b0, b1, b2, b3]
const NEXT = [1, 2, 3, 4, 5, 0], NEXTU = [-1, 2, 4, -1, 5, 1], UOFF = [1, 2, 0, 1, 0, 1, 2, 0]; // Vierkant-Modell: Ecken 1,2,4,5; Streifen lassen Ringe aus
// Richtig Low Poly: 39 Flächen. Ringe 2, 5 und 8 entfallen, Körper und Kopf sind vierkantig
const BOX = {
  m: { torso: [[.42,.42,0,.55,.70,0], [1.05,1.0,0,1.0,.95,0], [0,0,0,0,0,0], [.88,.88,0,.92,.70,0], [1.75,1.75,0,.98,1.10,0], [0,0,0,0,0,0]], skull: [[0,0,0,0,0,0], [.98,.98,0,.88,.98,0], [0,0,0,0,0,0], [.62,.66,0,.88,.45,0]], arm: [.048,.030,.020,.014], leg: [.064,.042,.041,.024,.015] },
  w: { torso: [[.38,.38,0,.55,.70,0], [1.02,.98,0,1.35,.90,0], [0,0,0,0,0,0], [.66,.66,0,.80,.60,0], [1.95,1.95,0,.95,1.25,0], [0,0,0,0,0,0]], skull: [[0,0,0,0,0,0], [.98,.98,0,.88,.98,0], [0,0,0,0,0,0], [.58,.62,0,.86,.42,0]], arm: [.037,.025,.017,.012], leg: [.066,.038,.036,.020,.013] }
};
// Schatten: nur der Umriss zählt, darum breitere Schultern bis an die Arme und ein kräftigerer Kopf
const SHADE = {
  m: { ...BOX.m, torso: [[.55,.55,0,.55,.70,0], [1.22,1.22,0,1.0,.95,0], [0,0,0,0,0,0], [.92,.92,0,.92,.70,0], [1.80,1.80,0,.98,1.10,0], [0,0,0,0,0,0]], skull: [[0,0,0,0,0,0], [1.12,1.12,0,.95,1.05,0], [0,0,0,0,0,0], [.74,.74,0,.88,.50,0]] },
  w: { ...BOX.w, torso: [[.50,.50,0,.55,.70,0], [1.25,1.25,0,1.35,.90,0], [0,0,0,0,0,0], [.74,.74,0,.80,.60,0], [1.98,1.98,0,.95,1.25,0], [0,0,0,0,0,0]], skull: [[0,0,0,0,0,0], [1.12,1.12,0,.95,1.05,0], [0,0,0,0,0,0], [.70,.70,0,.86,.45,0]] }
};
const MODELS = {
  m: { sh: .116, hip: .052, shY: .815, neck: .845, hipY: .52, up: .165, fo: .150, th: .245, shin: .245, foot: .105, head: .925, ear: .053, headF: .061,
    depth: .062, pel: .060,
    arm: [.043, .029, .020, .017], leg: [.060, .040, .041, .023, .015], nk: [.032, .030], heel: .021, ank: .044,
    //        vorn  hinten b0   b1   b2   b3
    torso: [ [.30, .30, .45, .45, .60, .70], [.92, .92, .75, .70, .85, .95], [.86, .90, 1.15, 1.02, .85, .95], [.92, .92, .92, .80, .62, .66], [1.62, 1.62, .98, .92, 1.05, 1.15], [0, 0, 0, 0, 0, 0] ],
    skull: [ [0, 0, 0, 0, 0, 0], [.80, .80, .80, .70, .72, .80], [.96, .96, 1.0, .84, .82, .94], [.50, .52, .92, .76, .12, .20] ] },
  w: { sh: .090, hip: .056, shY: .812, neck: .84, hipY: .525, up: .160, fo: .143, th: .248, shin: .245, foot: .095, head: .922, ear: .049, headF: .057,
    depth: .054, pel: .060,
    arm: [.034, .024, .017, .014], leg: [.062, .036, .036, .019, .013], nk: [.024, .022], heel: .019, ank: .041,
    torso: [ [.27, .27, .45, .45, .60, .70], [.90, .90, .70, .72, .85, .95], [.84, .86, 1.10, 1.62, .78, .85], [.66, .66, .86, .70, .52, .60], [1.80, 1.80, .92, .90, 1.20, 1.30], [0, 0, 0, 0, 0, 0] ],
    skull: [ [0, 0, 0, 0, 0, 0], [.80, .80, .80, .70, .72, .80], [.96, .96, 1.0, .84, .82, .94], [.50, .52, .92, .76, .12, .20] ] }
};
// Farbwelten: Hintergrund schwarz, dunkel/mittel/hell. Die Farb-RAM-Farbe darf nur 0-7 sein (Code 3).
const THEMES = {
  grau:  { name: 'Grau',  c: [11, 15, 1], code: [1, 2, 3] },
  blau:  { name: 'Blau',  c: [6, 14, 1],  code: [3, 1, 2] },
  haut:  { name: 'Haut',  c: [9, 8, 7],   code: [1, 2, 3] },
  gruen: { name: 'Grün',  c: [11, 5, 13], code: [1, 3, 2] }
};
// Fassungen für wechselnde Farbstimmungen, nicht in der Auswahl
Object.defineProperty(THEMES, 'blau2', { value: { c: [6, 14, 1], code: [1, 2, 3] } }); Object.defineProperty(THEMES, 'gruen2', { value: { c: [11, 5, 7], code: [1, 2, 3] } });
// Dunkle Farben für Einträge mit hellem Hintergrund, nur in Join
const DARK = { nacht: [0, 6, 4], rot: [0, 9, 2], schwarz: [0, 0, 0] }; for (const k in DARK) Object.defineProperty(THEMES, k, { value: { c: DARK[k], code: [1, 2, 3] } });
const LIGHT = (() => { const l = [-.55, -.62, -.56], n = Math.hypot(...l); return l.map(v => v / n); })();
const TCEN = [null, .02, .30, .62, .98, 1.22];                 // Ringlage zwischen Schulter- und Hüftmitte
const HCEN = [.98, .66, .02, -.70];                            // entlang Hals->Kopf, ab Kopfmitte
const sub = (a, b) => [a[0]-b[0], a[1]-b[1], a[2]-b[2]], add = (a, b, f = 1) => [a[0]+b[0]*f, a[1]+b[1]*f, a[2]+b[2]*f];
const dot = (a, b) => a[0]*b[0]+a[1]*b[1]+a[2]*b[2], cross = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
const unit = (a, d) => { const h = Math.hypot(...a); return h > 1e-6 ? a.map(v => v / h) : d; };

// 3D-Gelenke (17) + Kopfachsen -> Pose des Modells, Körpergröße 1, Wurzel bei 0
// pl: wie sicher steht der linke/rechte Fuß auf dem Boden (0-1), flat: Sohle dann waagerecht
// cut: nur ein Teil des Körpers ist zu sehen (Schnitte aus core.js); was fehlt, wird zu einem Stummel ohne Fläche zusammengelegt
function retarget(w, M, pl = [0, 0], flat = true, cut = null) {
  const J = i => [w[i*3], w[i*3+1], w[i*3+2]], dir = (a, b, d) => unit(sub(J(b), J(a)), d);
  const H = J(9).map((v, k) => (v + J(10)[k]) / 2), S = J(2).map((v, k) => (v + J(3)[k]) / 2);
  const up = unit(sub(S, H), [0, -1, 0]), a1 = unit(sub(J(2), J(3)), [1, 0, 0]), a2 = unit(sub(J(9), J(10)), [1, 0, 0]);
  const f1 = unit(cross(a1, up), [0, 0, -1]), f2 = unit(cross(a2, up), [0, 0, -1]);
  const p = [], h = [0, 0, 0], s = add(h, up, M.shY - M.hipY);
  p[2] = add(s, a1, M.sh); p[3] = add(s, a1, -M.sh); p[8] = add(h, a2, M.hip); p[9] = add(h, a2, -M.hip);
  p[1] = add(s, up, M.neck - M.shY);
  // Kopfhaltung aus Ohrachse und Nase (die Ohren liegen immer vor den Schultern, Hals->Ohr kippt sonst nach vorn)
  const ea = unit(J(17), a1); let nf = J(18); nf = unit(add(nf, ea, -dot(nf, ea)), f1);
  let hd = unit(cross(nf, ea), up); hd = unit(add(hd, nf, .12), up); if (dot(hd, up) < .72) { const e = unit(add(hd, up, -dot(hd, up)), f1); hd = add(up.map(q => q * .72), e, .694); }
  p[0] = add(p[1], hd, M.head - M.neck);
  p[4] = add(p[2], dir(2, 4, [0,1,0]), M.up); p[5] = add(p[3], dir(3, 5, [0,1,0]), M.up);
  p[6] = add(p[4], dir(4, 6, [0,1,0]), M.fo); p[7] = add(p[5], dir(5, 7, [0,1,0]), M.fo);
  p[10] = add(p[8], dir(9, 11, [0,1,0]), M.th); p[11] = add(p[9], dir(10, 12, [0,1,0]), M.th);
  p[12] = add(p[10], dir(11, 13, [0,1,0]), M.shin); p[13] = add(p[11], dir(12, 14, [0,1,0]), M.shin);
  // Stehende Füße auf eine gemeinsame Bodenhöhe bringen, das Knie gleicht aus
  const L = (M.th + M.shin) * .998, pw = pl[0] + pl[1], bot = [p[12][1] + M.ank, p[13][1] + M.ank]; let floor = -9;
  if (pw > .05) { floor = (bot[0] * pl[0] + bot[1] * pl[1]) / pw;
    for (const i of [0, 1]) { const a = p[12+i], q = p[8+i], hx = (a[0]-q[0]) ** 2 + (a[2]-q[2]) ** 2; floor = Math.min(floor, q[1] + Math.sqrt(Math.max(0, L*L - hx)) + M.ank + (1 - pl[i]) * .5); }
    for (const i of [0, 1]) { const q = p[8+i], a = p[12+i].slice(); a[1] += pl[i] * (floor - bot[i]); const v = sub(a, q), d = Math.min(L, Math.max(.05, Math.hypot(...v))), e = unit(v, [0, 1, 0]);
      let b = sub(p[10+i], q); b = add(b, e, -dot(b, e)); if (Math.hypot(...b) < .004) b = add(f2, e, -dot(f2, e)); b = unit(b, f2);
      const x = (M.th*M.th - M.shin*M.shin + d*d) / (2*d), y = Math.sqrt(Math.max(0, M.th*M.th - x*x)); p[10+i] = add(add(q, e, x), b, y); p[12+i] = add(q, e, d); } }
  // Fuß: Richtung von der Ferse zur Zehe (nicht vom Knöchel), stehend waagerecht
  let low = -9; for (const i of [0, 1]) { const sh = unit(sub(p[12+i], p[10+i]), [0, 1, 0]), hl = J(19+i); let fd = unit(sub(J(15+i), hl), unit([f2[0], 0, f2[2]], [0, 0, -1]));
    const pitch = Math.asin(Math.max(-1, Math.min(1, fd[1]))) * 57.3, tip = Math.max(0, Math.min(1, (pitch - 62) / 18)), g = flat ? pl[i] * (1 - tip) : 0; // über 80 Grad ist es echter Zehenstand
    let hz = Math.hypot(fd[0], fd[2]) > .15 ? unit([fd[0], 0, fd[2]]) : unit([f2[0], 0, f2[2]], [0, 0, -1]); fd = unit(add(fd.map(v => v * (1 - g)), hz, g), hz);
    let nd = unit(add(sh, fd, -dot(sh, fd)), [0, 1, 0]); nd = unit(add(nd.map(v => v * (1 - g)), [0, 1, 0], g), [0, 1, 0]);
    p[14+i] = add(add(p[12+i], nd, M.ank - M.leg[4]), fd, M.foot); low = Math.max(low, p[12+i][1] + nd[1] * M.ank, p[14+i][1] + M.leg[4]); }
  if (cut) { const lerp = (a, b, f) => a.map((v, k) => v + (b[k] - v) * f), to = (a, b, n) => add(b, unit(sub(b, a), [0, 1, 0]), n);
    // Unten aus dem Bild: Der Körper bleibt, wie er ist, nur seine Unterkante liegt am Schnitt. Dort schneidet der C64 ab
    const open = cut.edge && [0, 1].map(i => cut.leg[i] % 1 ? cut.leg[i] < 1 ? lerp(p[8+i], p[10+i], cut.leg[i])[1] : lerp(p[10+i], p[12+i], cut.leg[i] - 1)[1] : -9), arm = cut.edge ? cut.side : cut.arm;
    low = Math.max(p[8][1], p[9][1]) + .2 * (M.shY - M.hipY) * cut.t * Math.abs(up[1]);
    for (const i of [0, 1]) { const u = cut.leg[i], h = p[8+i];
      if (cut.edge && u % 1) { if (u <= 1) p[12+i] = to(h, p[10+i], .03); p[14+i] = to(p[10+i], p[12+i], .015); }
      else if (!u) p[10+i] = p[12+i] = p[14+i] = h;
      else { if (u <= 1) { p[10+i] = lerp(h, p[10+i], u); p[12+i] = to(h, p[10+i], .03); p[14+i] = to(h, p[12+i], .015); }
        else if (u < 3) { p[12+i] = lerp(p[10+i], p[12+i], u - 1); p[14+i] = to(p[10+i], p[12+i], .015); }
        low = Math.max(low, p[12+i][1], p[14+i][1]); }
     
      const a = arm[i], s = p[2+i]; if (a <= 1) { p[4+i] = lerp(s, p[4+i], a); p[6+i] = to(s, p[4+i], .02); } else if (a < 2) p[6+i] = lerp(p[4+i], p[6+i], Math.max(.15, a - 1)); }
    if (cut.edge) low = cut.t < 1 ? (p[2][1] + p[3][1]) / 2 * (1 - cut.t) + (p[8][1] + p[9][1]) / 2 * cut.t : open.some(v => v > -9) ? Math.min(...open.filter(v => v > -9)) : low; }
  // Kopf bleibt aufrecht zur Halsachse
  nf = unit(add(nf, hd, -dot(nf, hd)), f1); const er = unit(add(ea, hd, -dot(ea, hd)), a1);
  p[16] = f1.map(v => v * M.depth); p[17] = f2.map(v => v * M.pel); p[18] = er.map(v => v * M.ear); p[19] = nf.map(v => v * M.headF);
  const z = i => p[i][2], yaw = f => ((Math.round(Math.atan2(f[0], -f[2]) / Math.PI * 8) % 16) + 16) % 16;
  const cz = (z(2) + z(3)) / 2; let o = 0; const fr = .015;
  if ((z(2)*.4 + z(4)*.6) < cz + fr) o |= 1; if ((z(4) + z(6)) / 2 < cz + fr) o |= 2;
  if ((z(3)*.4 + z(5)*.6) < cz + fr) o |= 4; if ((z(5) + z(7)) / 2 < cz + fr) o |= 8;
  if (z(10) < z(8) - .13) o |= 16; if (z(11) < z(9) - .13) o |= 32;
  if (z(10) + z(12) < z(11) + z(13)) o |= 64; if (z(4) + z(6) < z(5) + z(7)) o |= 128;
  if (z(0) > cz + .07) o |= 256;
  if (Math.abs(hd[2]) < .38) o |= 1024; if (Math.abs(up[2]) < .38) o |= 2048;   // aufrecht: Rückseiten ohne Prüfung weglassen
  return { p, low, edge: !!(cut && cut.edge), yaw: [yaw(f1), yaw(f2), yaw(nf)], order: o };
}
const level = (n, soft) => { const u = unit(n, [0, 0, -1]), d = soft ? Math.max(0, dot(u, LIGHT)) * .62 + .34 : dot(u, LIGHT); return Math.max(0, Math.min(4, Math.round(-.1 + 4.4 * Math.max(0, d * .9 + .1)))); };
// alles, was der C64 über das Modell wissen muss; f = Pixel je Körpergröße; fast: 0 fein, 1 einfarbige Glieder, 2 = 39 Polygone, 3 = 31 Polygone, 5 = Schatten; low = halbe Höhe
function modelData(sex, f, fast, low) {
  const box = +fast > 1, M = box ? { ...MODELS[sex], ...(+fast === 5 ? SHADE : BOX)[sex] } : MODELS[sex], c64 = v => Math.max(-127, Math.min(127, Math.round(v * 64)));
  const rings = [...M.torso, ...M.skull].map(r => r.map(c64));
  const w = [...M.arm, ...M.leg, ...M.nk, M.heel].map(v => Math.max(1, Math.round(v * f)));
  // Schattierung: [Streifen 0-7][Drehung 0-15][Seite 0-5]
  const U = [M.sh, M.sh, M.sh, (M.sh + M.hip) / 2, M.hip, M.hip], cenY = [-(M.neck - M.shY), 0, .30*(M.shY-M.hipY), .62*(M.shY-M.hipY), 1.09*(M.shY-M.hipY), 1.25*(M.shY-M.hipY)];
  const hy = HCEN.map(t => -t * (M.head - M.neck));
  const pts = (r, u, v, y) => { const [a1, a2, b0, b1, b2, b3] = r; return [[0, y, -b0*v], [a1*u, y, -b1*v], [a2*u, y, b2*v], [0, y, b3*v], [-a2*u, y, b2*v], [-a1*u, y, -b1*v]]; };
  const R = [...M.torso.map((r, i) => pts(r, U[i], i < 3 ? M.depth : i === 3 ? (M.depth + M.pel) / 2 : M.pel, cenY[i])), ...M.skull.map((r, i) => pts(r, M.ear, M.headF, hy[i]))];
  const shade = [];
  for (const s of [0, 1, 2, 3, 4, 6, 7, 8]) for (let yw = 0; yw < 16; yw++) for (let q = 0; q < 6; q++) {
    const off = box ? UOFF[s > 5 ? s - 1 : s] : 1, nx = box ? NEXTU[q] : NEXT[q]; if (!off || nx < 0) { shade.push(0); continue; }
    const A = R[s][q], B = R[s][nx], C = R[s+off][nx], D = R[s+off][q]; let n = cross(sub(C, A), sub(D, B)); n = n.map(v => -v);
    // Normale nach außen
    const m = [(A[0]+B[0]+C[0]+D[0])/4, 0, (A[2]+B[2]+C[2]+D[2])/4]; if (dot(n, m) < 0) n = n.map(v => -v);
    const t = yw / 8 * Math.PI, c = Math.cos(t), si = Math.sin(t); n = [n[0]*c - n[2]*si, n[1], n[0]*si + n[2]*c]; const h = Math.hypot(n[0], n[2]) || 1; // Kopf: nur nach Seiten schattiert, sonst wirkt der Scheitel wie Haar oder Mütze
    shade.push((s > 5 ? level([n[0] / h, -.35, n[2] / h], true) : level(n)) | (n[2] / Math.hypot(...n) > .52 ? 128 : 0)); }
  const limb = []; for (let a = 0; a < 64; a++) for (const sg of [-1, 1]) { const t = a / 32 * Math.PI; limb.push(level([sg*Math.sin(t)*.75, -sg*Math.cos(t)*.75, -.66])); }
  return { rings, w, shade, limb, fast: +fast || 0, low: !!low };
}

// ---- dieselbe Rechnung wie auf dem C64: Koordinaten (40) + 3 Bytes -> Flächen ----
// probe(Teil 0 Rumpf / 1 Kopf, genau, einfach): prüft nur, ob der einfache Vergleich der Vorderseiten genügt
function faces(c, b, D, probe) {
  const P = i => [c[i*2], c[i*2+1]], F = [], mul = (v, k) => (v * k + 32) >> 6, h2 = p => [p[0] >> 1, p[1] >> (D.low ? 2 : 1)], sn = a => Math.round(64 * Math.sin((a & 255) * Math.PI / 128)), mid = (a, b) => [(a[0]+b[0]) >> 1, (a[1]+b[1]) >> 1];
  const S = mid(P(2), P(3)), H = mid(P(8), P(9)), U1 = [(c[4]-c[6]) >> 1, (c[5]-c[7]) >> 1], U2 = [(c[16]-c[18]) >> 1, (c[17]-c[19]) >> 1], Um = mid(U1, U2), V1 = P(16), V2 = P(17), Vm = mid(V1, V2);
  const D1 = [H[0]-S[0], H[1]-S[1]], hd = [c[0]-c[2], c[1]-c[3]];
  const cen = [P(1), ...[1, 19, 40, 70, 80].map(k => [S[0]+mul(D1[0], k), S[1]+mul(D1[1], k)]), ...[63, 42, 1, -45].map(k => [c[0]+mul(hd[0], k), c[1]+mul(hd[1], k)])];
  const Us = [U1, U1, U1, Um, U2, U2], Vs = [V1, V1, V1, Vm, V2, V2];
  const R = D.rings.map((r, i) => { const u = i < 6 ? Us[i] : P(18), v = i < 6 ? Vs[i] : P(19), q = cen[i], g = (a, s, b, t) => [q[0]+s*mul(u[0], a)+t*mul(v[0], b), q[1]+s*mul(u[1], a)+t*mul(v[1], b)];
    return [g(0,1,r[2],1), g(r[0],1,r[3],1), g(r[1],1,r[4],-1), g(0,1,r[5],-1), g(r[1],-1,r[4],-1), g(r[0],-1,r[3],1)].map(h2); });
  const box = D.fast > 1, off = s => box ? UOFF[s] : 1, nxt = box ? NEXTU : NEXT;
  // Schatten: je Streifen ein Viereck aus den äußersten Ecken beider Ringe
  const span = (R, k) => { let a = 1, b = 1; for (const q of [2, 4, 5]) { if (R[q][k] < R[a][k]) a = q; if (R[q][k] >= R[b][k]) b = q; } return [R[a], R[b]]; };
  const veil = (A, B) => { const m = k => B[1][k] + B[4][k] - A[1][k] - A[4][k], dx = m(0), dy = m(1), k = Math.abs(dx) >= Math.abs(dy) * (D.low ? 2 : 1) ? 1 : 0, up = (R, [p, q]) => { if (k) return [p, q]; const d = R[1][1] + R[4][1] - p[1] - q[1] >> 1; return [[p[0], p[1] + d], [q[0], q[1] + d]]; }, [a, b] = up(A, span(A, k)), [d, c] = up(B, span(B, k)); F.push([k ? dx >= 0 ? [a, d, c, b] : [d, a, b, c] : dy >= 0 ? [a, b, c, d] : [b, a, d, c], 0]); };
  const body = (r0, n, y, s0) => { if (D.fast === 5) { for (let s = 0; s < n; s++) if (off(s0+s)) veil(R[r0+s], R[r0+s+off(s0+s)]); return; } const easy = b[2] & (s0 ? 2 : 4); for (let s = 0; s < n; s++) { const o = off(s0+s); if (o) for (let q = 0; q < 6; q++) { const m = nxt[q]; if (m < 0) continue; const A = R[r0+s][q], B = R[r0+s][m], C = R[r0+s+o][m], E = R[r0+s+o][q], sh = D.shade[(s0+s)*96 + y[s]*6 + q], x = (C[0]-A[0])*(E[1]-B[1]) - (C[1]-A[1])*(E[0]-B[0]), w = B[0] + C[0] - A[0] - E[0];
    if (probe) probe(s0 ? 1 : 0, x, sh & 128 ? 0 : w); if (easy ? !(sh & 128) && w > 0 : x > 0) F.push([[A, B, C, E], sh & 127]); } } };
  const ang = (a, b) => Math.round(Math.atan2(b[1]-a[1], b[0]-a[0]) / Math.PI * 128) & 255, sg = v => (v & 255) > 127 ? (v & 255) - 256 : v & 255, av = (a, b) => (a + (sg(b - a) >> 1)) & 255;
  const ring = (p, a, w) => { const x = mul(sn(a), w), y = mul(-sn(a + 64), w); return [[p[0]-x, p[1]-y], p, [p[0]+x, p[1]+y]].map(h2); };
  const one = (r0, r1, a) => F.push([[r0[0], r0[2], r1[2], r1[0]], D.fast === 5 ? 0 : D.limb[(a >> 2) * 2]]);
  const strip = (r0, r1, a) => { if (D.fast & 1) { one(r0, r1, a); return; } const l = (a >> 2) * 2; F.push([[r0[0], r0[1], r1[1], r1[0]], D.limb[l]], [[r0[1], r0[2], r1[2], r1[1]], D.limb[l+1]]); };
  const W = D.w, L = {};
  for (const [k, s, e, h] of [['L', 2, 4, 6], ['R', 3, 5, 7]]) { const a = ang(P(s), P(e)), b2 = ang(P(e), P(h)), m = av(a, b2), r1 = ring(P(s), a, W[0]), r2 = ring(P(e), m, W[1]), r3 = ring(P(h), b2, W[2]);
    const cap = h2([P(s)[0] + mul(mul(-sn(a + 64), W[0]), 45), P(s)[1] - mul(mul(sn(a), W[0]), 45)]), hm = [P(h)[0]+((P(h)[0]-P(e)[0]) >> 1), P(h)[1]+((P(h)[1]-P(e)[1]) >> 1)];
    L['u'+k] = () => { if (!box) one([cap, cap, cap], r1, a); strip(r1, r2, a); }; L['f'+k] = () => { const hr = ring(hm, b2, W[3]); if (box) { strip(r2, hr, b2); return; } strip(r2, r3, b2); one(r3, hr, b2); }; }
  for (const [k, h, n, a0, to] of [['L', 8, 10, 12, 14], ['R', 9, 11, 13, 15]]) { const a = ang(P(h), P(n)), b2 = ang(P(n), P(a0)), d = [P(a0)[0]-P(n)[0], P(a0)[1]-P(n)[1]], ms = [P(a0)[0]+mul(d[0], 9), P(a0)[1]+mul(d[1], 9)], h0 = [P(a0)[0]+mul(d[0], 6), P(a0)[1]+mul(d[1], 6)], hs = [h0[0]-((P(to)[0]-h0[0]) >> 2), h0[1]-((P(to)[1]-h0[1]) >> 2)], f = ang(hs, P(to)), cf = [P(n)[0]+mul(d[0], 19), P(n)[1]+mul(d[1], 19)];
    const r = [ring(P(h), a, W[4]), ring(P(n), av(a, b2), W[5]), ring(cf, b2, W[6]), ring(ms, b2, W[7]), ring(hs, f, W[11]), ring(P(to), f, W[8])];
    L['l'+k] = () => { strip(r[0], r[1], a); if (box) strip(r[1], r[3], b2); else { strip(r[1], r[2], b2); strip(r[2], r[3], b2); } one(r[4], r[5], f); }; }
  const na = ang(P(1), P(0)); const neck = () => one(ring(P(1), na, W[9]), ring(P(0), na, W[10]), 224); // Hals immer dunkel, damit sich der Kopf abhebt
  const o = b[0] | (b[2] & 1) << 8, yc = b[1] >> 4, yp = b[1] & 15, yh = b[2] >> 4;
  const legs = v => { for (const k of o & 64 ? ['R', 'L'] : ['L', 'R']) if (!!(o & (k === 'L' ? 16 : 32)) === v) L['l'+k](); };
  const arms = v => { for (const k of o & 128 ? ['R', 'L'] : ['L', 'R']) { const s = k === 'L' ? 0 : 2; if (!!(o >> s & 1) === v) L['u'+k](); if (!!(o >> s & 2) === v) L['f'+k](); } };
  const head = () => { neck(); body(6, 3, [yh, yh, yh], 5); };
  arms(false); if (o & 256) head(); legs(false); body(0, 5, [yc, yc, yc, yp, yp], 0); if (!(o & 256)) head(); legs(true); arms(true);
  return F;
}
// 128x96 Bildpunkte, Wert 0..6 (Helligkeitsstufe+1)
function raster(F, buf, keep, end = 96) {
  if (!keep) buf.fill(0); const L = new Int16Array(96), R = new Int16Array(96);
  for (const [v, s] of F) { const q = v; let y0 = 99, y1 = -1; L.fill(127); R.fill(0);
    for (let i = 0; i < 4; i++) { const a = q[i], b = q[(i+1)&3]; if (a[1] === b[1]) continue; const dn = b[1] > a[1], [t, u] = dn ? [a, b] : [b, a], sl = (u[0]-t[0]) / (u[1]-t[1]);
      y0 = Math.min(y0, t[1]); y1 = Math.min(end, Math.max(y1, u[1])); for (let y = t[1]; y < u[1]; y++) if (y >= 0 && y < 96) (dn ? R : L)[y] = Math.floor(t[0] + .5 + sl * (y - t[1])); }
    for (let y = Math.max(0, y0); y < Math.min(96, y1); y++) for (let x = Math.max(0, L[y]); x < Math.min(128, R[y]); x++) buf[y*128+x] = s + 1; }
}
root.Poly = { DARK: Object.keys(DARK), MODELS, THEMES, retarget, modelData, faces, raster };
if (typeof module !== 'undefined') module.exports = root.Poly;
})(typeof window !== 'undefined' ? window : globalThis);
