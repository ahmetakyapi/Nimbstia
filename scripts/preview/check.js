// Interactive regressions against demo data only. No native calls or test runner required.
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');
const D = require('./demo');

(async () => {
  const browser = await chromium.launch();
  const errors = [];
  async function panel(file, width, height, lang = 'tr') {
    const page = await browser.newPage({ viewport: {width, height}, colorScheme: lang === 'tr' ? 'dark' : 'light', reducedMotion: 'reduce' });
    page.setDefaultTimeout(4000);
    page.on('pageerror', e => errors.push(file + ' ' + e.stack));
    await page.addInitScript(lang => {
      window.NB_LANG = lang;
      window.__msgs = [];
      const bridge = { postMessage: msg => window.__msgs.push(msg) };
      window.webkit = { messageHandlers: new Proxy({}, {get: () => bridge}) };
    }, lang);
    const [name, query] = file.split('?');
    await page.goto(pathToFileURL(resolve(__dirname, '../../' + name + '.html')).href + (query ? '?' + query : ''));
    return page;
  }
  const sent = (p, action) => p.evaluate(a => __msgs.filter(m => m.action === a), action);
  try {
    for (const lang of ['tr', 'en']) {
      const p = await panel('pulstia', 500, 800, lang);
      await p.clock.setFixedTime(new Date(2026, 11, 12, lang === 'tr' ? 1 : 13, 0));
      await p.evaluate(d => {Pulse.set(d); Pulse.open();}, D.POP);
      assert.equal(await p.locator('.hero').getAttribute('data-hour'), lang === 'tr' ? 'night' : 'day');
      assert.ok(await p.evaluate(() => document.querySelector('#app').getBoundingClientRect().bottom <= 800));
      await p.click('[data-act=portAsk][data-port="3000"]');
      assert.equal((await sent(p, 'port')).length, 0);
      await p.keyboard.press('Escape');
      assert.equal(await p.locator('[data-act=portCancel]').count(), 0);
      await p.click('[data-act=portAsk][data-port="3000"]');
      await p.click('[data-act=port][data-v=stop]');
      assert.deepEqual(await sent(p, 'port'), [{action:'port', v:'stop', port:3000, instance:101}]);
      await p.click('[data-id=meetings]');
      assert.equal((await sent(p, 'toggle')).at(-1).id, 'meetings');
      await p.click('[data-act=vpn]');
      assert.equal((await sent(p, 'vpn')).at(-1).v, 'disconnect');
      await p.keyboard.press('Meta+k');
      await p.fill('#kq', 'goruntusu');
      await p.click('[data-act=kcap][data-id=clipstia]');
      assert.equal((await sent(p, 'keyCapture')).at(-1).id, 'clipstia');
      await p.evaluate(b => {Pulse.go('battery'); Pulse.setBattery(b); Pulse.go('disk');}, D.BATT);
      assert.equal((await sent(p, 'diskClean')).length, 0);
      await p.evaluate(() => Pulse.close());
      assert.equal(await p.evaluate(() => NB.reduced()), true);
      await p.close();
    }
    console.log('Hub (TR/EN), stop confirmation, VPN, shortcuts, battery and disk OK');

    const c = await panel('clipboard', 1060, 660);
    await c.evaluate(d => { Clip.setItems(d); Clip.open(); }, D.CLIP);
    await c.keyboard.press('Meta+e');
    await c.fill('#ed', 'taslak');
    await c.evaluate(d => Clip.setItems(d), D.CLIP);
    assert.equal(await c.inputValue('#ed'), 'taslak');
    await c.keyboard.press('Escape');
    await c.fill('#q', 'nothing-in-the-list');
    await c.keyboard.press('Enter');
    assert.equal((await sent(c, 'paste')).length, 0);
    await c.keyboard.press('Escape');
    await c.evaluate(d => {Clip.setItems(d); Clip.openVideos();}, {...D.CLIP, videos: D.VIDEOS});
    assert.equal(await c.locator('.vcard').count(), D.VIDEOS.length);
    await c.waitForFunction(() => __msgs.some(m => m.action === 'videoRange' && m.ids.length > 0));
    await c.evaluate(d => {
      Clip.setItems({items:[],videos:Array.from({length:80},(_,i)=>({...d[0], id:'vid:' + i}))});
      Clip.openVideos();
    }, D.VIDEOS);
    await c.waitForFunction(() => __msgs.some(m => m.action === 'videoRange' && m.ids.includes('vid:0')));
    assert.ok((await sent(c, 'videoRange')).at(-1).ids.length < 24);
    await c.evaluate(() => Clip.close());
    await c.close();
    console.log('Clipboard drafts, empty search and video list OK');

    const l = await panel('layouts', 980, 680);
    await l.evaluate(d => {Layouts.setData(d); Layouts.open();}, D.LAYOUTS);
    await l.fill('#q','kod agirlikli');
    await l.keyboard.press('Alt+ArrowRight');
    assert.equal((await sent(l, 'ratio'))[0].id, 'code');
    await l.keyboard.press('Meta+9');
    assert.equal((await sent(l, 'apply')).length, 0);
    await l.keyboard.press('Enter');
    assert.equal((await sent(l, 'apply'))[0].id, 'code');
    await l.close();

    const r = await panel('projects', 1180, 700);
    await r.evaluate(([items,gh]) => {Projects.setGitHub(gh); Projects.setItems(items); Projects.open();}, [D.PROJECTS, D.GH]);
    await r.fill('#q','Nimbstia');
    await r.keyboard.press('Meta+9');
    assert.equal((await sent(r, 'vscode')).length, 0);
    await r.keyboard.press('Enter');
    assert.equal((await sent(r, 'vscode'))[0].path, '/Users/demo/Projects/Nimbstia');
    await r.close();
    console.log('Layout ratios, Turkish search, project and layout shortcuts OK');

    const s = await panel('shot', 1440, 900);
    await s.evaluate(init => {
      const c = document.createElement('canvas');
      c.width = c.height = 160;
      c.getContext('2d').fillRect(0,0,160,160);
      window.demo = c.toDataURL();
      Shot.begin({...init, mode:'photo',shape:'circle'}); Shot.setSrc(demo);
    }, D.SHOT_INIT);
    await s.click('#dock [data-opt=direct]');
    assert.equal((await sent(s, 'recPrefs')).at(-1).direct, true);
    await s.evaluate(() => {
      Shot.test({x:100,y:100,w:160,h:160},{objs:[]});
    });
    await s.keyboard.press('Meta+s');
    assert.equal((await sent(s, 'needCrop')).length, 1);
    await s.evaluate(() => Shot.setCrop(demo));
    await s.waitForFunction(() => __msgs.some(m => m.action === 'export'));
    assert.deepEqual(await s.evaluate(async () => {
      const img = new Image();
      img.src = 'data:image/png;base64,' + __msgs.find(m => m.action === 'export').data;
      await img.decode();
      const ctx = document.createElement('canvas').getContext('2d');
      ctx.drawImage(img,0,0);
      return [img.width, img.height, ctx.getImageData(0,0,1,1).data[3],ctx.getImageData(80,80,1,1).data[3]];
    }), [160,160,0,255]);
    await s.evaluate(init => {
      Shot.begin(init); Shot.setSrc(demo);
      Shot.test({x:200,y:160,w:680,h:460},{objs:[]});
    }, D.SHOT_INIT);
    await s.click('#vbar [data-fmt=gif]');
    await s.click('#vbar [data-opt=mic]');
    await s.click('#vbar [data-id=record]');
    const [record] = await sent(s, 'record');
    assert.ok(record.mic && record.fmt === 'gif' && record.w === 680);
    await s.evaluate(init => { Shot.begin({...init, gif:false}); Shot.setSrc(demo); }, D.SHOT_INIT);
    assert.ok(await s.isDisabled('#dock [data-fmt=gif]'));
    await s.close();

    const h = await panel('rec.hud?view=pill', 520, 100);
    await h.evaluate(d => Hud.pill(d), D.REC_PILL_PAUSED);
    await h.click('#discard');
    assert.equal((await sent(h, 'discard')).length, 0);
    await h.click('#discard');
    assert.equal((await sent(h, 'discard')).length, 1);
    await h.close();
    console.log('PNG transparency, capture preferences, video handoff and discard OK');
    assert.deepEqual(errors, []);
  } finally {
    await browser.close();
    if (errors.length) console.error(errors);
  }
})().catch(e => { console.error(e); process.exitCode = 1; });
