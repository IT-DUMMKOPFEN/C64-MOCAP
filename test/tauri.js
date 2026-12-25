// Selbsttest der Tauri-Fassung (nur mit --features selftest): läuft in beiden Fenstern mit und spielt die App durch
addEventListener('load', async () => {
  const call = window.__TAURI__.core.invoke, R = window.MOCAP_TESTROOT, sl = ms => new Promise(r => setTimeout(r, ms)), say = text => call('test_say', { text }); let bad = +localStorage.getItem('bad') || 0;
  const ok = async (c, t) => { if (!c) localStorage.setItem('bad', ++bad); await say((c ? 'ok      ' : 'FEHLER  ') + t); return c; };
  const wait = async (f, ms = 60000) => { for (const t = Date.now(); Date.now() - t < ms;) { try { if (f()) return true; } catch { /* noch nicht da */ } await sl(100); } return false; };
  const put = async (id, files) => { const d = new DataTransfer(); for (const [p, name] of files) d.items.add(new File([await call('test_read', { name: p[0] === '/' ? p : R + '/' + p })], name || p.split('/').pop(), { type: /mp4$/.test(p) ? 'video/mp4' : /png$/.test(p) ? 'image/png' : '' })); $(id).files = d.files; $(id).dispatchEvent(new Event('change', { bubbles: true })); };
  const click = (n, x) => document.querySelector(`[name=${n}][value="${x}"]`).click(), fits = () => document.body.scrollHeight <= innerHeight + 1 && [...document.querySelectorAll('fieldset')].every(f => f.scrollWidth <= f.clientWidth + 1);
  const out = window.MOCAP_TESTOUT;
  try {
    if (!location.pathname.endsWith('join.html')) {
      localStorage.clear(); bad = 0; await say(navigator.userAgent); await ok(await wait(() => ready), 'Oberfläche geladen, ' + $('asys').textContent);
      for (const l of ['en', 'de']) { click('lg', l); await sl(100); await ok($('pick').textContent === (l === 'en' ? 'Open video' : 'Video öffnen'), 'Sprache ' + l); } $('theme').click(); await sl(300); $('theme').click();
      $('bman').click(); await sl(500); await ok($('man').open && $('mbody').querySelectorAll('h2').length > 10, 'Anleitung'); $('man').close();
      await put('vf', [['examples/demo.mp4']]); await ok(await wait(() => v.videoWidth > 0 && secs.length, 20000), 'Video geladen ' + v.videoWidth + ' x ' + v.videoHeight + ' ' + $('msg').textContent);
      const gl = webgl(); await ok(gl, 'WebGL 2');
      if (gl) for (const [cx, name] of [['1', 'schnell'], ['2', 'genau']]) { window.TESTFPS = 10; $('cx').value = cx; secs = [newSec(1, cx === '1' ? 6 : 3, [[.12, .02, .42, .96], null, null])]; sel = 0; changed(); const t = performance.now(); $('go').click(); await sl(100); const done = await wait(() => !busy, 400000), S = secs[0].got[0] ? secs[0].got[0].S : [], ms = performance.now() - t;
        await ok(done && S.length && S.filter(q => q.lm).length > S.length * .8, 'Erkennung ' + name + ': ' + S.filter(q => q.lm).length + ' von ' + S.length + ' Bildern in ' + (ms / 1000).toFixed(1) + ' s, ' + $('msg').textContent); if (cx === '1') { window.KEEP = secs[0]; } }
      if (window.KEEP) { $('cx').value = '1'; secs = [window.KEEP]; sel = 0; changed(); await sl(300);
        await put('sf', [['examples/demo.sid']]); await ok(await wait(() => sid && enc && enc.music && !calc), 'SID: ' + $('sidi').textContent);
        for (const d of ['bones', 'bonesp', 'poly', 'box']) { click('d', d); await sl(300); await ok(await wait(() => enc && !calc && !job) && fits(), d + ' umgerechnet, Layout passt'); }
        v.pause(); await sl(500); for (const [b, e] of [['prg', 'prg'], ['asm', 'asm'], ['dat', 'mocap']]) { $(b).click(); await ok(await wait(() => new RegExp('demo[^/]*\\.' + e).test($('out').textContent), 15000), 'gespeichert: ' + $('out').textContent.split('/').pop()); }
        await say('BILD haupt'); await sl(4000); $('bjoin').click(); } else await call('test_done', { code: 1 });
      return;
    }
    await ok(await wait(() => ready), 'Join-Fenster geladen'); await put('df', [[out + '/demo.mocap'], [out + '/demo.mocap', 'Tanz 2.mocap']]); await ok(await wait(() => enc && !running && clips.length === 2), 'Join: zwei Bewegungen');
    $('tt').value = 'IT-DUMMKOPFEN'; $('tt').oninput(); $('bt').value = 'Tauri auf dem Mac +++ Grüße'; $('bt').oninput(); await put('sf', [['examples/demo.sid']]); await put('chf', [['test/charset.png']]);
    await ok(await wait(() => enc && enc.music && enc.join.texts.top && font && !running && !checking), 'Join: Texte, SID, Zeichensatz ' + (font ? Object.keys(font.chars).length : 0));
    for (const q of ['g_organ', 'g_ball', 'g_stripes']) { $(q).checked = true; $(q).onchange(); } $('order').children[1].click(); $('g_rainbow').click(); await sl(300); await ok(await wait(() => enc && !running) && enc.join.scene.voices && enc.join.scene.list.length === 2 && fits(), 'Join: Effekte je Eintrag, Lichtorgel mit drei Stimmen, Layout passt');
    $('chx').click(); await sl(300); await wait(() => enc && !running); $('prg').click(); await ok(await wait(() => /-join\.prg/.test($('out').textContent), 15000), 'Join: PRG gespeichert'); await sl(300); const sum = () => JSON.stringify([enc.bits.length, enc.join.ticks, [...enc.jext]]), a = sum(); $('psave').click(); await wait(() => /mocapjoin/.test($('lmsg').textContent), 15000); const f = $('lmsg').textContent.match(/\/\S.*\.mocapjoin/); await ok(f && !dirty, 'Join: Projekt gespeichert');
    clips = []; order = []; lists(); rebuild(); await sl(500); dirty = false; await put('pf', [[f[0]]]); await ok(await wait(() => enc && !running && !checking && enc.music && clips.length === 2) && (await sl(500), await wait(() => enc && !running)) && a === sum(), 'Join: Projekt geöffnet, alles wie vorher');
    await say('BILD join'); await sl(4000); await ok(!bad, 'fertig, Fehler: ' + bad); await call('test_done', { code: bad ? 1 : 0 });
  } catch (e) { await ok(false, String(e && e.message || e) + ' ' + (e && e.stack)); await call('test_done', { code: 1 }); }
});
