// Interactive regressions against demo data only. No native calls or test runner required.
//   node scripts/preview/check.js [part...]     without a part: all of them, one after the other
// The parts do not depend on each other; scripts/check.sh runs them side by side on a machine with enough cores.
const PARTS = ['hub-tr', 'hub-en', 'themes', 'clipboard', 'windows', 'clipstia', 'offline'];
const asked = process.argv.slice(2);
if (asked[0] === '--list') { console.log(PARTS.join(' ')); process.exit(); }
if (asked.some(a => !PARTS.includes(a))) { console.error('parts: ' + PARTS.join(' ')); process.exit(2); }
const part = name => !asked.length || asked.includes(name);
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
  // Exercise the system colour scheme and both manual overrides, including app-local CSS.
  // Measure both stops of the primary and selection gradients, not just the page background.
  async function checkTheme(page) {
    const results = await page.evaluate(async () => {
      const root = document.documentElement, restore = root.getAttribute('data-theme');
      const el = document.querySelector('[data-tool]') || document.body;
      const faces = await Promise.all(['Geist','Geist Mono'].map(name => document.fonts.load('500 13px "' + name + '"', 'Çığ İşlem 123')));
      const probe = document.createElement('span');
      probe.style.setProperty('transition','none','important');
      el.append(probe);
      // color-mix() resolves to color(srgb …) with fractional channels. Sample the
      // rendered colour instead of parsing it as an integer rgb() string.
      const ctx = document.createElement('canvas').getContext('2d', {willReadFrequently:true});
      const luminance = token => {
        probe.style.color = 'var(--' + token + ')';
        ctx.fillStyle = getComputedStyle(probe).color;
        ctx.fillRect(0,0,1,1);
        return ctx.getImageData(0,0,1,1).data.subarray(0,3).reduce((sum, n, i) => {
          const c = n / 255;
          return sum + [0.2126,0.7152,0.0722][i] * (c <= .04045 ? c/12.92 : ((c+.055)/1.055)**2.4);
        }, 0);
      };
      const themes = {};
      for (const mode of ['auto','dark','light']) {
        if (mode === 'auto') root.removeAttribute('data-theme');
        else root.dataset.theme = mode;
        const style = getComputedStyle(el);
        const contrast = {};
        function compare(fg, bg) {
          const a = luminance(fg), b = luminance(bg);
          contrast[fg + '/' + bg] = (Math.max(a,b)+.05) / (Math.min(a,b)+.05);
        }
        for (const bg of ['bg','card','pane','pv-bg','pv-card','selection','accent-soft']) {
          for (const fg of ['text','muted','faint','accent-ink']) compare(fg,bg);
        }
        for (const fg of ['ok','danger','warn']) compare(fg,'card');
        if (el.dataset.tool === 'pastia') {
          for (const fg of ['key','str','num','com','fn','punc','prop']) compare('c-'+fg,'pv-card');
        }
        for (const bg of ['primary-base','primary-end']) compare('on-primary',bg);
        compare('on-danger','danger-fill');
        themes[mode] = {accent:style.getPropertyValue('--accent').trim(),contrast};
      }
      probe.remove();
      if (restore === null) root.removeAttribute('data-theme');
      else root.setAttribute('data-theme', restore);
      const icons = Array.from(document.querySelectorAll('.ti .ico, img.mark, img.tmark, #hint img, .quick .rc img'));
      const paths = icons.map(i => i.src || getComputedStyle(i).backgroundImage.slice(5,-2));
      await Promise.all(paths.map(src => { const img = new Image(); img.src = src; return img.decode(); }));
      return {fonts:faces.every(a => a.length > 0), paths, themes, system:matchMedia('(prefers-color-scheme: dark)').matches ? 'dark':'light'};
    });
    assert.ok(results.fonts, page.url());
    assert.equal(results.themes.dark.accent,'#9fbbff');
    assert.equal(results.themes.light.accent,'#2453d6');
    assert.deepEqual(results.themes.auto,results.themes[results.system]);
    for (const name of ['light','dark']) {
      for (const [pair,ratio] of Object.entries(results.themes[name].contrast)) {
        assert.ok(ratio >= 4.5, `${page.url()} ${name} ${pair} ${ratio.toFixed(2)}:1`);
      }
    }
    const expected = page.url().includes('pulstia.html') ? 10 : page.url().includes('rec.hud.html') ? 0 : 1;
    assert.equal(new Set(results.paths).size, expected);
    assert.equal(results.paths.filter(p => p.endsWith('.png')).length,expected === 10 ? 5 : 0);
    assert.ok(results.paths.every(p => /\.(svg|png)$/.test(p)));
  }
  const sent = (p, action) => p.evaluate(a => __msgs.filter(m => m.action === a), action);
  try {
    async function checkSearch(page) {
      await checkTheme(page);
      await page.fill('#q','example');
      await page.click('.clear-query');
      assert.equal(await page.inputValue('#q'),'');
      assert.equal(await page.locator('#q:focus').count(),1);
      await page.keyboard.press('F6');
      assert.equal(await page.locator('.command-bar .tb:focus').count(),1);
      for (let i = 0; i < 4 && !await page.locator('#theme:focus').count(); i++) await page.keyboard.press('ArrowRight'); // Pastia: İndir, list mode, theme
      assert.equal(await page.locator('#theme:focus').count(),1);
      await page.keyboard.press('Enter');
      assert.equal((await sent(page,'toggleTheme')).length,1);
      await page.keyboard.press('Tab');
      if (await page.locator('#stayBtn:focus').count()) await page.keyboard.press('Tab'); // Pastia: Açık Tut
      assert.equal(await page.locator('#closeBtn:focus').count(),1);
      await page.keyboard.press('Escape');
      assert.equal(await page.locator('#q:focus').count(),1);
      await page.click('#theme');
      assert.equal((await sent(page,'toggleTheme')).length,2);
    }
    for (const lang of ['tr', 'en'].filter(l => part('hub-' + l))) {
      const p = await panel('pulstia', D.HUB_WIDTH, 800, lang);
      await p.clock.setFixedTime(new Date(2026, 11, 12, lang === 'tr' ? 1 : 13, 0));
      await p.evaluate(d => Pulse.open(d), D.SOLO);
      assert.equal(await p.locator('.dial strong').textContent(), lang === 'tr' ? '%99' : '99%');
      assert.equal(await p.locator('.quota-title').textContent(), lang === 'tr' ? 'Haftalık Kullanım' : 'Weekly Usage');
      assert.equal(await p.locator('.quick [data-id=lock] small').textContent(), lang === 'tr' ? 'Hemen Kilitle' : 'Lock Now');
      assert.equal(await p.locator('.tools .ti').count(), 5);
      assert.equal(await p.locator('.quota-line .delta').count(), 1);
      await p.evaluate(d => {
        d.claude.limits[0].today = 0;
        Pulse.set(d);
      }, D.SOLO);
      assert.equal(await p.locator('.quota-line .delta').count(), 0);
      assert.equal(await p.locator('.sys .sw4 button').count(), 4);
      await checkTheme(p);
      assert.equal(await p.locator('.tools .wt').first().isVisible(), true);
      assert.ok(await p.evaluate(() => document.querySelector('.claude').getBoundingClientRect().bottom < document.querySelector('.tools').getBoundingClientRect().top));
      await p.waitForFunction(() => document.fonts.status === 'loaded' && app.classList.contains('show') && scrollEl.scrollHeight <= scrollEl.clientHeight + 2, null, {timeout:2500});
      assert.equal(await p.locator('.quick [role=switch]').count(), 0);
      assert.equal(await p.locator('.quick .rt small').count(), 4);
      await p.click('[data-act=power][data-id=awake]');
      await p.click('[data-act=duration][data-v="60"]');
      assert.equal((await sent(p,'awakeFor')).length,0);
      await p.click('[data-act=awakeFor]');
      assert.equal((await sent(p,'awakeFor'))[0].minutes,60);
      await p.evaluate(d => Pulse.set({...d,toggles:{awake:true},power:{awakeUntil:Date.now()/1000+3600}}), D.SOLO);
      assert.ok(await p.locator('[data-act=awakeFor]').isDisabled());
      assert.match(await p.locator('.power-art strong').innerText(),/^1 (sa|h)/);
      await p.click('[data-act=duration][data-v="30"]');
      assert.ok(await p.locator('[data-act=awakeFor]').isEnabled());
      await p.keyboard.press('Escape');
      await p.click('[data-act=power][data-id=saver]');
      assert.equal(await p.locator('.gallery .sample').count(),12);
      assert.equal(await p.locator('.sample.aurora span').textContent(),lang === 'tr' ? 'Kuzey Işıkları' : 'Northern Lights');
      assert.equal(await p.evaluate(async () => {
        const pictures = [...document.querySelectorAll('.sample')].map(el => getComputedStyle(el,'::before').backgroundImage);
        const urls = pictures.filter(v => v.startsWith('url('));
        for (const url of urls) {
          const img = new Image(); img.src = url.slice(5,-2); await img.decode();
          if (img.naturalWidth !== 960 || !img.src.endsWith('-preview.jpg')) return 0;
          if (window.NB_LANG === 'tr') {
            const full = new Image();
            full.src = img.src.replace('-preview.jpg', '-5k.jpg');
            await full.decode();
            if (full.naturalWidth !== 5120 || full.naturalHeight !== 2880) throw Error(full.src);
          }
        }
        return urls.length;
      }),10);
      await p.click('[data-act=saverStyle][data-v=midnight]');
      assert.equal((await sent(p,'saverStyle'))[0].style, 'midnight');
      await p.click('.scene .next');
      await p.click('.scene .next');
      assert.equal(await p.locator('.scene.istanbul').count(),1);
      await p.locator('.sample.istanbul').focus();
      await p.keyboard.press('ArrowDown');
      assert.equal(await p.locator('.sample.aurora:focus[aria-pressed=true]').count(),1);
      await p.click('[data-act=saverClock]');
      assert.equal(await p.locator('.scene time').isVisible(),false);
      assert.equal((await sent(p,'saverClock'))[0].enabled,false);
      await p.click('[data-act=saverHub]');
      assert.equal((await sent(p,'saverHub'))[0].enabled,true);
      await p.click('[data-act=saverIdle][data-v="10"]');
      assert.equal((await sent(p,'saverIdle'))[0].minutes,10);
      await p.click('.power [data-id=saver]');
      assert.equal((await sent(p,'toggle')).at(-1).id,'saver');
      await p.keyboard.press('Escape');
      assert.match(await p.locator('.hero').evaluate(el => getComputedStyle(el,'::before').backgroundImage),/aurora-preview/);
      await p.click('.quick [data-id=awake] small');
      assert.equal((await sent(p, 'toggle')).at(-1).id, 'awake');
      const mic = p.locator('.quick [data-id=mic]');
      await mic.focus();
      await p.keyboard.press('Space');
      assert.equal((await sent(p, 'toggle')).at(-1).id, 'mic');
      await p.evaluate(d => Pulse.set({...d,toggles:{mic:true,awake:true}}), D.SOLO);
      assert.equal(await mic.getAttribute('aria-pressed'), 'false');
      assert.equal(await p.locator('.quick .rt[data-id=awake]').getAttribute('aria-pressed'), 'true');
      assert.equal(await p.evaluate(() => document.activeElement.dataset.id), 'mic');
      await p.evaluate(d => Pulse.set({...d,toggles:{micUnavailable:true}}), D.SOLO);
      assert.ok(await mic.isDisabled());
      assert.equal(await mic.locator('small').textContent(), lang === 'tr' ? 'Kullanılamıyor' : 'Unavailable');
      await p.click('[data-act=cpu]');
      const list = [{name:'Test',cpu:16.7,mb:4096}];
      const sample = {list,byCpu:list,cpuLoad:12, cores:8,usedMB:2048,memMB:8192,memPct:25};
      await p.evaluate(d => Pulse.setProcs(d),sample);
      assert.equal(await p.locator('.reading b').textContent(), lang === 'tr' ? '%16,7' : '16.7%');
      await p.click('[data-act=procs]');
      await p.evaluate(() => Pulse.setProcs({list:{}}));
      assert.equal(await p.locator('.ib.busy').count(),0);
      await p.keyboard.press('Escape');
      await p.click('[data-act=memory]');
      await p.evaluate(d => Pulse.setProcs(d),sample);
      assert.equal(await p.locator('.reading b').textContent(), '4 GB');
      await p.evaluate(d => Pulse.open(d), D.POP);
      assert.ok(await p.evaluate(() => document.querySelector('.hero').nextElementSibling.matches('.wrow') && document.querySelector('.wrow').nextElementSibling.matches('.tools')));
      await p.keyboard.press('End');
      await p.waitForFunction(() => scrollEl.scrollTop > 0 && !scrollEl.classList.contains('more-below'));
      await p.keyboard.press('Home');
      assert.equal(await p.locator('.hero').getAttribute('data-hour'), lang === 'tr' ? 'night' : 'day');
      assert.ok(await p.evaluate(() => document.querySelector('#app').getBoundingClientRect().bottom <= 800));
      await p.click('[data-act=portAsk][data-port="3000"]');
      assert.equal((await sent(p, 'port')).length, 0);
      await p.keyboard.press('Escape');
      assert.equal(await p.locator('[data-act=portCancel]').count(), 0);
      await p.click('[data-act=portAsk][data-port="3000"]');
      await p.click('[data-act=port][data-v=stop]');
      assert.deepEqual(await sent(p, 'port'), [{action:'port', v:'stop', port:3000, instance:101}]);
      assert.deepEqual(await p.locator('.hbar button').evaluateAll(els => els.map(el => el.dataset.act)), ['flip','close']);
      await p.click('[data-act=vpn]');
      assert.equal((await sent(p, 'vpn')).at(-1).v, 'disconnect');
      await p.evaluate(d => Pulse.set({...d,health:'warn',dev:{...d.dev,ms:null}}), D.POP);
      assert.equal(await p.locator('.vpn .vchip').innerText(),lang === 'tr' ? 'Bağlı' : 'Online');
      assert.equal(await p.locator('.vpn .vlat b').last().innerText(),lang === 'tr' ? 'Yanıt Yok' : 'No Reply');
      await p.evaluate(d => Pulse.set({...d,health:'warn',dev:{...d.dev,note:'Doğrulanıyor…'},vpn:{...d.vpn,uncertain:true}}),D.POP);
      assert.equal(await p.locator('.vpn [data-act=vpn]').count(),0);
      assert.equal(await p.locator('.vpn .vchip').innerText(),lang === 'tr' ? 'Doğrulanıyor…' : 'Verifying…');
      await p.click('.vpn .vbtn[data-act=check]');
      // unclear and not connected: Connect stays on offer, "check again" alone would be a dead end
      await p.evaluate(d => Pulse.set({...d,health:'down',dev:{...d.dev,note:'Durum Belirsiz'},vpn:{...d.vpn,connected:false,uncertain:true}}),D.POP);
      assert.equal(await p.locator('.vpn [data-act=vpn][data-v=connect]').count(),1);
      await p.evaluate(d => Pulse.set({...d,health:'down',vpn:{...d.vpn,connected:false,several:true,profile:'Home'}}),D.POP);
      assert.equal(await p.locator('.vpn .vpick b').innerText(),'Home');
      // two limits: the day over the week, each row with its own number, bar and reset time
      const rows = await p.evaluate(() => [...document.querySelectorAll('.claude .cbr')].map(r => ({ name: r.querySelector('.cbt > span').innerText,
        value: r.querySelector('.cbt b').innerText, resets: r.querySelector('.cbx').innerText,
        bar: Math.round([...r.querySelectorAll('.cbm i')].reduce((n, i) => n + parseFloat(i.style.width), 0)) })));
      assert.deepEqual(rows.map(r => [r.name, r.value, r.bar]), lang === 'tr' ? [['Günlük','%71',71],['Haftalık','%33',33]] : [['Daily','71%',71],['Weekly','33%',33]]);
      assert.ok(rows[0].resets.includes('00:20') && rows[1].resets.includes('12:00'), 'each limit shows its own reset time');
      // Turkish: the ending follows the last number that is spoken (kırk'ta, on üç'te); English has one phrase
      for (const [at, tr] of [['13:40','’ta'],['13:00','’te'],['14:20','’de'],['09:36','’da'],['22:10','’da']]) {
        await p.evaluate(([d,at]) => Pulse.set({...d,claude:{...d.claude,limits:[{...d.claude.limits[0],fullAt:at},d.claude.limits[1]]}}),[D.POP,at]);
        assert.equal((await p.locator('.claude .td.hot').innerText()).replace(/\s+/g,' '), lang === 'tr' ? `Bu Hızla ${at}${tr} Dolar` : `Full by ${at} at This Pace`);
      }
      await p.evaluate(d => Pulse.set({...d,claude:{...d.claude,limits:[{label:'Günlük',percent:28,resets:'Bugün 14:20',perHour:6},d.claude.limits[1]]}}),D.POP);
      assert.equal(await p.locator('.claude .cbr').first().locator('.td').innerText(), lang === 'tr' ? '+%6/sa' : '+6%/h');
      // one limit keeps its name and stays a single row
      await p.evaluate(d => Pulse.set({...d,claude:{...d.claude,limits:[{label:'Oturum Limiti',percent:12,resets:'14:20'}]}}),D.POP);
      assert.equal(await p.locator('.claude .cbr').count(),1);
      assert.equal(await p.locator('.claude .cbt > span').first().innerText(), lang === 'tr' ? 'Oturum' : 'Session');
      await p.evaluate(d => Pulse.set({...d,health:'down',vpn:{...d.vpn,connected:false,several:true,profile:'Home'}}),D.POP);
      assert.equal(await p.locator('.claude .cup').count(),1);
      assert.equal(await p.locator('.claude .cbr:last-child .cbt .cup').count(),1,'freshness sits in the last meter row');
      const cards = await p.evaluate(() => ['.vpn','.claude'].map(q => Math.round(document.querySelector(q).getBoundingClientRect().height)));
      assert.ok(cards[0] === cards[1] && cards[0] <= 205,'the top cards stay short: ' + cards);
      assert.ok(await p.evaluate(() => { const s = document.querySelector('.claude .chs'); return s.scrollWidth <= s.parentElement.clientWidth; }),'the session line fits');
      await p.evaluate(d => Pulse.set({...d,dev:{...d.dev,samples:[]}}),D.POP);
      assert.equal(await p.locator('.vpn .vspark').count(),1,'the graph is there from the first reading');
      await p.click('.claude .chd[data-act=sessions]');
      await p.evaluate(d => { Pulse.open(d); Pulse.set({...d,health:'down',vpn:{...d.vpn,connected:false,several:true,profile:'Home'}}); },D.POP);
      await p.click('.vpn .vpick');
      assert.equal((await sent(p, 'vpn')).at(-1).v, 'profile');
      assert.ok((await sent(p,'check')).length);
      await p.evaluate(d=>Pulse.set(d),D.POP);
      // search: typing on the home screen opens it, a title match leads, Return runs the row's own action
      await p.keyboard.type('pas');
      assert.equal(await p.inputValue('#fq'), 'pas');
      assert.equal(await p.locator('.fr.sel').getAttribute('data-id'), 'clip');
      await p.keyboard.press('Enter');
      assert.equal((await sent(p, 'tool')).at(-1).id, 'clip');
      assert.equal(await p.locator('.hero').count(), 1);
      await p.click('.fsearch');
      await p.keyboard.press('ArrowUp'); // wraps to the last row
      assert.equal(await p.locator('.fr.sel').getAttribute('data-act'), 'reload');
      await p.fill('#fq', lang === 'tr' ? 'disk' : 'cleanup');
      await p.keyboard.press('Enter');
      assert.equal(await p.locator('.fr').count(), 0);
      assert.ok(await p.locator('.dsum, .drow, .vhead').first().isVisible());
      await p.keyboard.press('Escape');
      await p.keyboard.press('/');
      await p.fill('#fq', 'zzzz');
      await p.keyboard.press('Enter');
      assert.equal(await p.locator('.kempty').count(), 1);
      await p.keyboard.press('Escape');
      await p.keyboard.press('Meta+k');
      await p.fill('#kq', 'goruntusu');
      await p.click('[data-act=kcap][data-id=clipstia]');
      assert.equal((await sent(p, 'keyCapture')).at(-1).id, 'clipstia');
      await p.evaluate(b => {Pulse.go('battery'); Pulse.setBattery(b); Pulse.go('disk');}, D.BATT);
      assert.equal((await sent(p, 'diskClean')).length, 0);
      await p.click('.drow.bin');
      await p.click('[data-act=dclean]');
      assert.equal((await sent(p, 'diskClean')).length, 0);
      await p.evaluate(d => Pulse.set({...d,diskCare:{items:{}}}), D.POP);
      assert.equal(await p.locator('.drow').count(),0);
      await p.evaluate(() => Pulse.close());
      assert.equal(await p.evaluate(() => NB.reduced()), true);
      await p.close();
    }
    if (part('hub-tr') || part('hub-en')) console.log('Hub, stop confirmation, VPN, shortcuts, battery and disk OK');

    if (part('themes')) {
    const native = await panel('pulstia',D.HUB_WIDTH,790);
    await native.evaluate(d => { window.NB_NATIVE=true; Pulse.open(d); },D.SOLO);
    assert.equal((await sent(native,'saverGallery')).length,0);
    await native.evaluate(d => Pulse.set({...d,power:{style:'silk',matchHub:true}}), D.SOLO);
    assert.deepEqual((await sent(native,'saverGallery'))[0].ids,{silk:true});
    await native.click('[data-act=power][data-id=saver]');
    assert.equal(Object.keys((await sent(native,'saverGallery'))[1].ids).length,9);
    await native.evaluate(() => Pulse.setGallery({silk:'assets/saver/silk-preview.jpg'}));
    await native.click('.sample.silk');
    assert.equal((await sent(native,'saverGallery')).length,2);
    assert.match(await native.locator('.scene').evaluate(el=>getComputedStyle(el,'::before').backgroundImage),/silk-preview/);
    await native.close();
    console.log('Gallery assets, lazy loading, keyboard navigation and header OK');

    }

    if (part('clipboard')) {
    const c = await panel('clipboard', 1060, 660);
    // Açık Tut: the button shows what Lua answered, and only then does the top bar move the window
    const bar = () => c.locator('.tool-name').dispatchEvent('mousedown', { button: 0 });
    await c.evaluate(() => Clip.stay(false));
    await bar(); assert.equal((await sent(c, 'drag')).length, 0);
    await c.keyboard.press('Meta+Shift+P');
    assert.deepEqual((await sent(c, 'stay')).map(m => m.on), [true]);
    await c.evaluate(() => Clip.stay(true));
    assert.equal(await c.getAttribute('#stayBtn', 'aria-pressed'), 'true');
    await bar(); assert.equal((await sent(c, 'drag')).length, 1);
    await c.evaluate(() => Clip.stay(false));
    const longCode = 'const value = "' + 'x'.repeat(1800) + '";\nKaydet\nSil';
    const codeData = {...D.CLIP, items:[{...D.CLIP.items[0], text:longCode, len:longCode.length, lines:3}]};
    await c.evaluate(d => Clip.open(d), codeData);
    const wrap = c.locator('.pv-code .wrap-lines');
    const lines = c.locator('.pv-code ol');
    const source = await lines.textContent();
    await wrap.click();
    assert.equal(await wrap.getAttribute('aria-pressed'), 'false');
    assert.equal(await lines.evaluate(el => getComputedStyle(el.firstChild).whiteSpace), 'pre');
    assert.ok(await lines.evaluate(el => el.scrollWidth > el.clientWidth));
    await c.focus('#closeBtn');
    await c.keyboard.press('Tab');
    assert.ok(await wrap.evaluate(el => document.activeElement === el));
    await c.keyboard.press('Enter');
    assert.equal(await wrap.getAttribute('aria-pressed'), 'true');
    assert.equal(await lines.evaluate(el => getComputedStyle(el.firstChild).whiteSpace), 'pre-wrap');
    assert.ok(await lines.evaluate(el => el.scrollWidth <= el.clientWidth));
    assert.equal(await lines.textContent(), source);
    await c.keyboard.press('Escape');
    assert.equal(await c.locator('#q:focus').count(), 1);
    const codeEn = await panel('clipboard', 800, 600, 'en');
    await codeEn.evaluate(d => Clip.open(d), codeData);
    assert.equal(await codeEn.locator('.wrap-lines').getAttribute('aria-label'), 'Wrap Lines');
    assert.deepEqual(await codeEn.locator('.pv-code li').allTextContents(), longCode.split('\n'));
    await codeEn.close();
    await c.evaluate(d => Clip.open(d), D.CLIP);
    await checkSearch(c);
    await c.click('#kinds [data-k=link]');
    assert.equal(await c.locator('#kinds [data-k=link]').getAttribute('aria-pressed'),'true');
    await c.click('#kinds [data-k=all]');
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
    assert.ok(await c.evaluate(() => {
      const other = document.querySelector('.vcard[data-v="1"]');
      Clip.videoThumbs({'vid:0':{p:'',w:1920,h:1080,dur:43}});
      return other.isConnected && !!document.querySelector('.vcard.sel .vpo.nopo');
    }));
    // an edit left for another row or by losing focus waits as a draft; Esc drops it
    const three = {...D.CLIP, items: ['aaa', 'bbb', 'ccc'].map((text, i) => ({id:'t' + i, kind:'text', text, len:3, words:1, lines:1, t:1000 - i}))};
    await c.evaluate(d => Clip.open(d), three);
    await c.keyboard.press('Meta+e');
    await c.fill('#ed', 'aaa taslak');
    await c.locator('#list .row').nth(1).click();
    assert.equal(await c.locator('#ed').count(), 0);
    await c.locator('#list .row').nth(0).click();
    await c.keyboard.press('Meta+e');
    assert.equal(await c.inputValue('#ed'), 'aaa taslak');
    await c.evaluate(() => Clip.close());
    await c.evaluate(d => Clip.open(d), three);
    await c.keyboard.press('Meta+e');
    assert.equal(await c.inputValue('#ed'), 'aaa taslak');
    await c.keyboard.press('Escape');
    await c.keyboard.press('Meta+e');
    assert.equal(await c.inputValue('#ed'), 'aaa');
    await c.keyboard.press('Escape');
    // deleting: once per press, never from the press that clears the search, and ⌘Z brings it back
    const deletes = async () => (await sent(c, 'delete')).length;
    const before = await deletes();
    await c.keyboard.down('Meta');
    await c.keyboard.down('Backspace'); await c.keyboard.down('Backspace'); await c.keyboard.down('Backspace');
    await c.keyboard.up('Backspace'); await c.keyboard.up('Meta');
    assert.equal(await deletes(), before + 1);
    await c.evaluate(() => Clip.deleted(false));
    assert.ok(await c.locator('#vtoast.on').isVisible());
    await c.keyboard.press('Meta+z');
    assert.equal((await sent(c, 'undo')).length, 1);
    await c.fill('#q', 'a');
    await c.keyboard.press('Meta+Backspace');
    assert.equal(await deletes(), before + 1);
    // two copies of one second stay in the order they were sent; a long text is looked up beyond its start
    await c.evaluate(d => Clip.open(d), {...three, items: [
      {id:'z9', kind:'text', text:'new', len:3, words:1, lines:1, t:5}, {id:'a1', kind:'text', text:'old', len:9000, words:1, lines:1, t:5, truncated:true}]});
    assert.match(await c.locator('#list .row').nth(0).textContent(), /new/);
    await c.fill('#q', 'uzakta');
    await c.waitForFunction(() => __msgs.some(m => m.action === 'search' && m.q === 'uzakta'));
    await c.evaluate(() => Clip.found({q:'uzakta', ids:['a1']}));
    assert.equal(await c.locator('#list .row').count(), 1);
    await c.fill('#q', '');
    // İndir page: the top-bar button opens it, a typed link is looked up, Esc goes back to the clipboard
    await c.evaluate(d => Clip.setItems(d), D.CLIP);
    // in a link's own preview Return downloads while the choices are open: one main action, and the strip says so
    await c.evaluate(() => {const id = view.find(x => classify(x) === 'link').id; Clip.dlOpen({id}); Clip.dlInfo({id,title:'Talk',duration:100,heights:[{height:1080,size:1e8,h264:true},{height:720,size:5e7,h264:true}],audioSize:1e7});});
    assert.deepEqual(await c.locator('#preview .btn.primary').allInnerTexts().then(a => a.map(x => x.replace(/\s*↩\s*/, ''))), ['İndir']);
    assert.match(await c.locator('#foot').innerText(), /İndir/); assert.doesNotMatch(await c.locator('#foot').innerText(), /Yapıştır/);
    await c.evaluate(() => { dl.sheet = null; refresh(); });
    await c.click('#dlBtn');
    assert.ok(await c.locator('#dlv .dl-idle').isVisible());
    assert.equal(await c.locator('.query, #kinds').evaluateAll(els => els.filter(e => e.offsetWidth).length), 0);
    assert.equal(await c.locator('#dlu:focus').count(), 1);
    await c.fill('#dlu', 'youtu.be/abc123');
    await c.keyboard.press('Enter');
    assert.equal((await sent(c, 'dlUrl')).at(-1).url, 'https://youtu.be/abc123');
    // the sheet: arrows pick a quality, the track trims, Return on the same address starts the download
    const info = {id:'yt',title:'Demo',site:'YouTube',duration:600,ffmpeg:true,subs:['tr'],heights:[{height:1080,size:6e8,h264:true},{height:720,size:3e8,h264:true}],audioSize:3e7};
    const sheet = o => c.evaluate(o => {Clip.dlOpen({id:'yt',tab:true}); Clip.dlInfo(o);}, o);
    await sheet(info);
    assert.ok(await c.locator('[data-dl=start]').isVisible());
    assert.equal(await c.locator('#dlForm .btn').isVisible(), false);
    await c.keyboard.press('ArrowDown');
    assert.equal(await c.locator('.ds-q [aria-checked=true]').getAttribute('data-q'), '720');
    await c.click('.ds-opt[data-k=trim]');
    const track = await c.locator('.tr-track').boundingBox();
    await c.mouse.move(track.x + 1, track.y + 10); await c.mouse.down();
    await c.mouse.move(track.x + track.width / 2, track.y + 10); await c.mouse.up();
    await c.waitForFunction(() => document.querySelector('.dl-trim input').value === '5:00');
    const kept = (await sent(c, 'delete')).length;
    await c.locator('.dl-trim input').first().focus();
    await c.keyboard.press('Meta+Backspace');
    assert.equal((await sent(c, 'delete')).length, kept);
    await sheet(info);
    await c.keyboard.press('ArrowDown');
    if (!await c.locator('.dl-trim input').count()) await c.click('.ds-opt[data-k=trim]');
    await c.locator('.dl-trim input').first().fill('5:00'); await c.keyboard.press('Tab');
    assert.match(await c.locator('.ds-go .sum').innerText(), /720p.*5:00.*150 MB/);
    await c.locator('#dlu').focus();
    await c.keyboard.press('Enter');
    assert.deepEqual(JSON.parse(JSON.stringify((await sent(c, 'dlStart')).at(-1))), {action:'dlStart', id:'yt', opts:{title:'Demo', height:720, from:300}});
    // progress patches the row it has; a finished download gets a new one
    const job = {id:'a',state:'running',title:'Demo',percent:10,speed:1e6,eta:9,total:1e8};
    await c.evaluate(j => {Clip.downloads({jobs:[j,{...j,id:'b'}]}); window.__row = document.querySelector('.dk[data-job=a]');}, job);
    await c.evaluate(j => Clip.downloads({jobs:[{...j,id:'c'},{...j,percent:50},{...j,id:'b'}]}), job);
    assert.deepEqual(await c.locator('.dlv-list .dk').evaluateAll(els => els.map(e => e.dataset.job)), ['c','a','b']);
    assert.ok(await c.evaluate(() => __row.isConnected && __row.querySelector('.p').textContent === '%50'));
    await c.locator('.dk[data-job=a] [data-dk=dlCancel]').focus();
    await c.keyboard.press('Enter');
    assert.equal((await sent(c, 'dlCancel')).at(-1).job, 'a');
    await c.evaluate(j => Clip.downloads({jobs:[{...j,state:'done'}]}), job);
    assert.equal(await c.locator('.dlv-list .dk.done').count(), 1);
    await c.locator('#dlu').focus();
    await sheet(info);
    await c.fill('#dlu', 'https://youtu.be/other');
    assert.ok(await c.locator('#dlForm .btn').isVisible());
    for (let i = 0; i < 3; i++) await c.keyboard.press('Escape'); // closes the sheet, clears the field, leaves the page
    assert.equal(await c.locator('#dlv').isVisible(), false);
    assert.equal(await c.locator('#q:focus').count(), 1);
    await c.evaluate(() => Clip.close());
    await c.close();
    console.log('Clipboard drafts, empty search and video list, İndir page OK');
    }

    if (part('windows')) {
    const l = await panel('layouts', 980, 680);
    await l.evaluate(d => Layouts.open(d), D.LAYOUTS);
    for (const [width,height] of [[800,550],[980,680]]) {
      await l.setViewportSize({width,height});
      await l.waitForFunction(() => {
        const rect = q => document.querySelector(q)?.getBoundingClientRect();
        const a = rect('#content .nb-glide'), b = rect('.card.sel');
        return a && b && ['left','top','width','height'].every(k => Math.abs(a[k]-b[k]) < 2);
      }, null, {timeout:3000});
    }
    assert.ok(await l.evaluate(() => {
      const cards = document.querySelector('.grid').querySelectorAll('.card');
      return cards[5].getBoundingClientRect().bottom <= document.querySelector('#content').getBoundingClientRect().bottom;
    }), 'two complete rows of window layouts at 980×680');
    // the placements of the window in front are in view beside them; dragging the line sets the ratio
    assert.ok(await l.evaluate(() => [...document.querySelectorAll('#side .card')].length >= 15 && document.querySelector('#side').scrollHeight <= document.querySelector('#side').clientHeight + 1));
    const line = await l.locator('.card[data-i="3"] .split').boundingBox();
    await l.mouse.move(line.x + 9, line.y + 30); await l.mouse.down();
    await l.mouse.move(line.x + 28, line.y + 30, {steps:3}); await l.mouse.up();
    const drag = (await sent(l, 'ratio')).pop();
    assert.equal(drag.id, 'half'); assert.equal(drag.value, .6);
    assert.equal((await sent(l, 'apply')).length, 0);
    await l.evaluate(() => { __msgs.length = 0; });
    await checkSearch(l);
    await l.fill('#q','kod agirlikli');
    await l.keyboard.press('Alt+ArrowRight');
    assert.equal((await sent(l, 'ratio'))[0].id, 'code');
    await l.keyboard.press('Meta+9');
    assert.equal((await sent(l, 'apply')).length, 0);
    await l.keyboard.press('Enter');
    assert.equal((await sent(l, 'apply'))[0].id, 'code');
    await l.close();

    const r = await panel('projects', 1180, 700);
    await r.evaluate(() => Projects.open({items:{},busy:{pulling:{},removing:{}}}));
    assert.equal(await r.locator('#list .row').count(),0);
    await r.evaluate(([items,gh]) => {Projects.setGitHub(gh); Projects.open(items);}, [D.PROJECTS, D.GH]);
    await r.evaluate(d => Projects.worktree('/Users/demo/Projects/Nimbstia',d), D.WT);
    for (const [width,height] of [[1180,700],[880,600],[720,600]]) {
      await r.setViewportSize({width,height});
      await r.waitForFunction(() => {
        const body = document.querySelector('.pv-body');
        return body.scrollWidth <= body.clientWidth &&
          document.querySelector('.wt-n.add b').getBoundingClientRect().bottom <= body.getBoundingClientRect().bottom;
      }, null, {timeout:3000});
    }
    await r.setViewportSize({width:1180,height:700});
    await checkSearch(r);
    await r.keyboard.press('Shift+Tab');
    assert.equal(await r.locator('#kinds [aria-pressed=true]').count(),1);
    await r.keyboard.press('Tab');
    assert.equal(await r.locator('#kinds [data-k=all]').getAttribute('aria-pressed'),'true');
    await r.fill('#q','Nimbstia');
    await r.click('.copy-path');
    assert.equal(await r.locator('.pv-path').textContent(), '/Users/demo/Projects/Nimbstia');
    assert.deepEqual((await sent(r,'copy')).map(m => m.path), ['/Users/demo/Projects/Nimbstia']);
    await r.waitForFunction(() => document.activeElement.id === 'q'); // a click hands the focus back to the search
    // everything the pointer can do is within reach of the keyboard: toolbar, GitHub strip, details, history
    await r.keyboard.press('F6');
    for (let i = 0; i < 30 && !(await r.evaluate(() => document.activeElement.dataset.gh === 'commits')); i++) await r.keyboard.press('Tab');
    await r.keyboard.press('Enter');
    assert.equal(await r.locator('.gpop').count(), 1);
    assert.equal(await r.evaluate(() => document.activeElement.dataset.gh), 'commits');
    await r.keyboard.press('Escape');
    assert.equal(await r.locator('.gpop').count(), 0);
    for (let i = 0; i < 30 && !(await r.evaluate(() => 'hist' in document.activeElement.dataset)); i++) await r.keyboard.press('Shift+Tab');
    await r.keyboard.press('Enter');
    assert.equal(await r.evaluate(() => document.activeElement.id), 'hq');
    await r.keyboard.press('Escape');
    assert.equal(await r.evaluate(() => document.activeElement.id), 'q');
    await r.keyboard.press('F6');
    for (let i = 0; i < 40 && !(await r.evaluate(() => document.activeElement.dataset.act === 'terminal')); i++) await r.keyboard.press('Tab');
    await r.keyboard.press('Enter');
    assert.equal((await sent(r, 'terminal')).length, 1);
    await r.keyboard.press('Escape');
    assert.equal(await r.evaluate(() => document.activeElement.id), 'q');
    // a sheet opened by keyboard owns Enter and Esc: Esc cancels it for good
    await r.evaluate(() => { document.querySelector('[data-act=terminal]').focus(); __msgs.length = 0; openSheet({title:'t',lead:'',items:[],checks:[],ok:'Sil',onOk(){ post({action:'removed'}); }}); });
    await r.keyboard.press('Escape');
    assert.equal(await r.evaluate(() => sheet), null);
    await r.evaluate(() => { document.querySelector('[data-act=terminal]').focus(); openSheet({title:'t',lead:'',items:[],checks:[],ok:'Sil',onOk(){ post({action:'removed'}); }}); });
    await r.keyboard.press('Enter');
    assert.deepEqual(await r.evaluate(() => __msgs.map(m => m.action).filter(a => a !== 'log')), ['removed']);
    await r.keyboard.press('Meta+9');
    assert.equal((await sent(r, 'vscode')).length, 0);
    await r.keyboard.press('Enter');
    assert.equal((await sent(r, 'vscode'))[0].path, '/Users/demo/Projects/Nimbstia');
    await r.close();
    console.log('Layout ratios, Turkish search, project and layout shortcuts OK');
    }

    if (part('clipstia')) {
    const s = await panel('shot', 1440, 900);
    await s.evaluate(init => {
      const c = document.createElement('canvas');
      c.width = c.height = 160;
      c.getContext('2d').fillRect(0,0,160,160);
      window.demo = c.toDataURL();
      Shot.begin({...init, mode:'photo',shape:'circle'}); Shot.setSrc(demo);
    }, D.SHOT_INIT);
    await checkTheme(s);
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
    // blur over the edge of the selection: every pixel in the exported PNG is opaque and none is the original stripe
    await s.evaluate(init => {
      const c = document.createElement('canvas'); c.width = 1440; c.height = 900;
      const g = c.getContext('2d'); for (let x = 0; x < 1440; x += 2) { g.fillStyle = x % 4 ? '#fff' : '#000'; g.fillRect(x, 0, 2, 900); }
      window.stripes = c.toDataURL();
      const k = document.createElement('canvas'); k.width = 160; k.height = 160;
      k.getContext('2d').drawImage(c, 100, 100, 160, 160, 0, 0, 160, 160); window.cropped = k.toDataURL();
      __msgs.length = 0;
      Shot.begin(init); Shot.setSrc(stripes);
    }, D.SHOT_INIT);
    await s.waitForTimeout(200);
    await s.evaluate(() => Shot.test({x:100,y:100,w:160,h:160},{objs:[{t:'blur',a:[-.1225,-.1225],b:[.503,.503],w:3}]}));
    await s.keyboard.press('Meta+s');
    await s.evaluate(() => Shot.setCrop(cropped));
    await s.waitForFunction(() => __msgs.some(m => m.action === 'export'));
    assert.deepEqual(await s.evaluate(async () => {
      const img = new Image(); img.src = 'data:image/png;base64,' + __msgs.find(m => m.action === 'export').data; await img.decode();
      const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
      const g = c.getContext('2d'); g.drawImage(img, 0, 0);
      const d = g.getImageData(0, 0, 76, 76).data; let sharp = 0, clear = 0;
      for (let i = 0; i < d.length; i += 4) { if (d[i + 3] < 255) clear++; if (d[i] < 8 || d[i] > 247) sharp++; }
      return {sharp, clear};
    }), {sharp:0, clear:0});
    // drawings: another capture mode or a click outside clears them, ⌘Z brings them back; Esc asks once
    const mark = {t:'rect',a:[.1,.1],b:[.4,.4],w:3,color:'#f00'};
    await s.evaluate(({init, mark}) => {
      __msgs.length = 0; Shot.begin(init); Shot.setSrc(stripes);
      Shot.test({x:200,y:160,w:300,h:260},{objs:[mark]});
    }, {init: {...D.SHOT_INIT, mode: 'photo'}, mark});
    // the two bars never cover each other, wherever a small selection sits
    for (const [x, y] of [[200,160],[4,4],[1200,4],[4,780],[1200,780],[600,400]]) {
      await s.evaluate(([x, y]) => Shot.test({x, y, w:200, h:110},{objs:[]}), [x, y]);
      const [a, b] = await Promise.all(['#tools', '#actions'].map(q => s.locator(q).boundingBox()));
      assert.ok(a.x >= b.x + b.width || b.x >= a.x + a.width || a.y >= b.y + b.height || b.y >= a.y + a.height, `bars overlap at ${x},${y}`);
      assert.ok(b.x >= 0 && b.y >= 0 && b.x + b.width <= 1440 && b.y + b.height <= 900);
    }
    await s.evaluate(mark => Shot.test({x:200,y:160,w:300,h:260},{objs:[mark]}), mark);
    await s.keyboard.press('2');
    await s.keyboard.press('Meta+z');
    await s.keyboard.press('Escape');
    assert.equal((await sent(s, 'close')).length, 0);
    assert.ok(await s.locator('#note').isVisible());
    await s.keyboard.press('Escape');
    assert.equal((await sent(s, 'close')).length, 1);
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

    const editor = await panel('rec', 1212, 792);
    await checkTheme(editor);
    // WebKit counts the last piece twice when a paused MediaRecorder is stopped: the movie would end with a still
    // picture as long as that piece. Pieces are joined by pausing; the last one is stopped while recording.
    await editor.evaluate(() => {
      window.recorder = [];
      for (const k of ['pause', 'resume', 'stop']) {
        const f = MediaRecorder.prototype[k];
        MediaRecorder.prototype[k] = function () { recorder.push(k + ':' + this.state); return f.call(this); };
      }
      const rate = Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, 'playbackRate'); // no need to wait for all of it
      Object.defineProperty(HTMLMediaElement.prototype, 'playbackRate', { get: rate.get, set(v) { rate.set.call(this, v * 6); } });
    });
    await editor.evaluate(() => { const c = document.createElement('canvas'); c.width = 1440; c.height = 900; c.getContext('2d').fillRect(0, 0, 1440, 900); window.rec_desk = c.toDataURL(); });
    await editor.evaluate(`(${D.REC_DEMO})(rec_desk).then(o => Rec.load(o))`);
    await editor.waitForFunction('window.__recReady === true');
    await editor.evaluate(() => { recorder.length = 0; Rec.split(4); Rec.exportNow({ fmt: 'mp4', res: 720, fps: 30 }); });
    await editor.waitForFunction(() => __msgs.some(m => m.action === 'done'), null, { timeout: 20000 });
    assert.deepEqual(await editor.evaluate(() => recorder), ['pause:recording', 'resume:paused', 'pause:recording', 'resume:paused', 'stop:recording']);
    await editor.evaluate(() => Rec.saved({ name: 'Ekran Kaydı 2026-12-26 12.38.40.mp4', path: '/x.mp4' }));
    assert.ok(await editor.evaluate(() => { const r = document.querySelector('.sheet').getBoundingClientRect(); return [...document.querySelectorAll('.sheet .btn')].every(b => { const q = b.getBoundingClientRect(); return q.left >= r.left + 16 && q.right <= r.right - 16; }); }), 'the buttons stay inside the sheet');
    await editor.close();
    console.log('Theme overrides, SVG and PNG icons, offline fonts, text contrast and command bar OK');
    const h = await panel('rec.hud?view=pill', 520, 100);
    await h.evaluate(d => Hud.pill(d), D.REC_PILL_PAUSED);
    await checkTheme(h);
    assert.equal(await h.textContent('#discard'), 'Sil');
    await h.evaluate(d => Hud.pill(d), D.REC_PILL);
    assert.equal(await h.textContent('#discard'), 'Sil', 'the button that deletes says so while recording too');
    await h.click('#discard');
    assert.equal((await sent(h, 'discard')).length, 0);
    await h.click('#discard');
    assert.equal((await sent(h, 'discard')).length, 1);
    await h.close();
    console.log('PNG transparency, capture preferences, video handoff and discard OK');
    }

    if (part('offline')) {
    // A 5K data URL may decode fine as an Image but exceed the CSS variable size limit.
    // Exercise the actual offline build and the background painted by the full-screen control.
    require('node:child_process').execFileSync(process.execPath, [resolve(__dirname, 'showcase.js')]);
    const demo = await browser.newPage({viewport:{width:2560,height:1440},deviceScaleFactor:2,reducedMotion:'reduce'});
    demo.on('pageerror', e => errors.push(e.message));
    await demo.goto(pathToFileURL(resolve(__dirname, 'out/Nimbstia.html')).href);
    await demo.click('.quick [data-id=saver]');
    const overlay = demo.locator('#simulated');
    assert.deepEqual(await overlay.evaluate(async el => {
      const img = new Image();
      img.src = getComputedStyle(el).backgroundImage.slice(5,-2);
      await img.decode();
      return [img.naturalWidth, img.naturalHeight, el.clientWidth * devicePixelRatio, el.clientHeight * devicePixelRatio];
    }), [5120,2880,5120,2880]);
    await demo.keyboard.press('Escape');
    assert.ok(await overlay.isHidden());
    assert.equal(await overlay.evaluate(el => el.style.backgroundImage),'');
    await demo.click('.quick [data-id=saver]');
    await demo.waitForTimeout(1050);
    await overlay.evaluate(el => el.dispatchEvent(new MouseEvent('mousemove',{movementX:300})));
    assert.ok(await overlay.isVisible());
    await overlay.evaluate(el => el.dispatchEvent(new MouseEvent('mousemove',{movementX:-170})));
    assert.ok(await overlay.isHidden());
    await demo.click('.quick [data-id=mic]');
    assert.deepEqual(await demo.locator('.quick [data-id=mic]').evaluate(el => [
      el.querySelector('small').textContent, el.getAttribute('aria-pressed'),
      getComputedStyle(el.querySelector('.rc'),'::after').content !== 'none'
    ]), ['Sessiz','false',true]);
    await demo.close();
    console.log('Offline 5K background, exit and muted mic OK');
    }
    assert.deepEqual(errors, []);
  } finally {
    await browser.close();
    if (errors.length) console.error(errors);
  }
})().catch(e => { console.error(e); process.exitCode = 1; });
