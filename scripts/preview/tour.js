// The product tour in the README, filmed from the real panels with demo data.
//   node scripts/preview/tour.js [--lang tr|en] [--out dir]     -> assets/tour-<lang>.mp4, .webp (README loop), .jpg (still)
//   node scripts/preview/tour.js --draft hub,download           -> only these scenes, small and fast, in scripts/preview/out
// Needs playwright (see shoot.js) and ffmpeg. Every scene runs in its own page, several at a time. Time is
// stepped by hand, one frame at a time: timers and requestAnimationFrame through Playwright's clock, CSS and
// Web Animations by setting their currentTime. So the film is smooth and the same on a slow machine.
const path = require('path'), fs = require('fs'), os = require('os');
const { spawn, execFileSync } = require('child_process');
const { chromium } = require('playwright');
const D = require('./demo.js');
const ROOT = path.resolve(__dirname, '../..');
const arg = k => { const i = process.argv.indexOf(k); return i > 0 ? process.argv[i + 1] : null; };
const only = arg('--draft')?.split(','), langs = arg('--lang') ? [arg('--lang')] : ['tr', 'en'];
const FPS = only ? 10 : 30, W = 1600, H = 900, SCALE = only ? .6 : 1.2;
const out = path.resolve(arg('--out') || (only ? path.join(__dirname, 'out') : path.join(ROOT, 'assets')));
const START = new Date(2026, 11, 12, 22, 24, 20), NOW = START.getTime() / 1000;

const TEXT = {
  tr: {
    open: 'Mac’in menü çubuğunda beş araç.', quick: 'Uyanık tut, sessize al, kilitle. Hepsi tek tıkla.', find: 'Yazmaya başla, aradığını bulsun.',
    pastia: 'Kopyaladığın her şey, aranabilir.', indir: ['Video İndir', 'Bağlantıyı yapıştır, kaliteyi ve bölümü seç.'],
    clipstia: 'Ekranı dondur, seç, üzerine çiz.', panestia: 'Pencereleri tek tuşla yerleştir.', repostia: 'Bütün Git depoların bir arada.',
    fine: 'macOS 13.3+ · Türkçe ve İngilizce · MIT', find1: 'ek', title: 'İstanbul 4K: Boğaz’da Gün Batımı', by: 'Demo Kanalı',
  },
  en: {
    open: 'Five tools in your Mac’s menu bar.', quick: 'Stay awake, mute, lock. One click each.', find: 'Start typing to find anything.',
    pastia: 'Everything you copied, searchable.', indir: ['Download Video', 'Paste a link, pick the quality and the part.'],
    clipstia: 'Freeze the screen, select, draw on it.', panestia: 'Arrange your windows with one key.', repostia: 'All your Git repositories in one place.',
    fine: 'macOS 13.3+ · English and Turkish · MIT', find1: 'sc', title: 'Istanbul in 4K: Sunset on the Bosphorus', by: 'Demo Channel',
  },
};
const HUB = { ...D.SOLO, now: NOW, status: { text: 'Her Şey Yolunda', tone: 'ok' },
  claude: { plan: 'Max', updatedAgo: '2 dk önce', limits: [{ label: 'Günlük', percent: 28, resets: 'Yarın 00:20', perHour: 6 }, { label: 'Haftalık', percent: 42, resets: 'Cumartesi 12:00', today: 7 }], sessions: [] },
  system: { ...D.SOLO.system, mem: 58, disk: 412, diskUsed: 57, diskUsedGB: 582 } };
const LINK = 'https://www.youtube.com/watch?v=bosphorus4k';

// ---------------------------------------------------------------- the camera
class Take {
  constructor(page, lang, sink) { Object.assign(this, { page, lang, sink, n: 0, ms: 0, x: 800, y: 980 }); this.t = TEXT[lang]; }
  get panel() { return this.page.frames().find(f => f !== this.page.mainFrame() && !f.isDetached()); }
  stage(fn, ...a) { return this.page.evaluate(([fn, a]) => Stage[fn](...a), [fn, a]); }
  run(js) { return this.panel.evaluate(js); }
  async step() {
    const next = Math.round(++this.n * 1000 / FPS), d = next - this.ms; this.ms = next;
    await this.page.clock.runFor(d);
    await Promise.all(this.page.frames().map(f => f.evaluate(ms => {
      const seen = window.__seen || (window.__seen = new WeakMap());
      for (const a of document.getAnimations()) {
        if (!seen.has(a)) { if (a.playState === 'finished') continue; seen.set(a, ms); a.pause(); }
        const t = ms - seen.get(a), end = a.effect.getComputedTiming().endTime;
        if (t >= end) a.finish(); else a.currentTime = t;
      }
    }, this.ms)));
    const shot = await this.page.screenshot({ type: 'jpeg', quality: 96, animations: 'allow', caret: 'initial' });
    if (!this.sink.write(shot)) await new Promise(r => this.sink.once('drain', r));
  }
  async wait(ms) { for (const end = this.ms + ms; this.ms < end - 1;) await this.step(); }
  async to(x, y, ms = 520) {
    const { x: x0, y: y0 } = this, from = this.ms;
    do {
      const q = Math.min(1, (this.ms + 1000 / FPS - from) / ms), e = q < .5 ? 4 * q ** 3 : 1 - (2 - 2 * q) ** 3 / 2;
      this.x = x0 + (x - x0) * e; this.y = y0 + (y - y0) * e - Math.sin(Math.PI * e) * Math.min(26, Math.abs(x - x0) * .06);
      await this.stage('cursor', this.x, this.y); await this.page.mouse.move(this.x, this.y); await this.step();
      if (q === 1) break;
    } while (true);
  }
  async at(sel, fx = .5, fy = .5) {
    const b = await (typeof sel === 'string' ? this.panel.locator(sel).first() : sel).boundingBox();
    if (!b) throw Error('Not on screen: ' + sel);
    return [b.x + b.width * fx, b.y + b.height * fy];
  }
  async go(sel, ms, fx, fy) { await this.to(...await this.at(sel, fx, fy), ms); }
  async down() { await this.stage('cls', '#cur', 'down'); await this.page.mouse.down(); await this.wait(90); }
  async up() { await this.page.mouse.up(); await this.stage('cls', '#cur', 'down', false); await this.step(); }
  async click(sel, ms) { if (sel) await this.go(sel, ms); await this.down(); await this.up(); }
  async type(text, ms = 85) { for (const c of text) { await this.page.keyboard.insertText(c); await this.wait(ms); } }
  async key(k, ms = 260) { await this.page.keyboard.press(k); await this.wait(ms); }
  // what the Lua side would do with a message of the panel
  async host(fn, arg) { await this.panel.evaluate(([src, arg]) => { window.__host = (0, eval)('(' + src + ')')(arg); }, [fn.toString(), arg]); }
  async load(file, x, y, w, h, scale, screen) {
    await this.stage('frame', '../../' + file + '.html', x, y, w, h, scale, !!screen);
    await this.panel.waitForURL(u => u.pathname.endsWith(file + '.html')); await this.panel.evaluate(() => document.fonts.ready.then(() => 0));
  }
  async theme(t) { await this.stage('theme', t); if (this.panel) await this.panel.evaluate(t => { document.documentElement.dataset.theme = t; }, t); }
  // one tool: the heading and its keys, then the panel under it
  async tool(icon, name, text, keys, w, open) {
    await this.stage('head', { icon, name, text, keys, w });
    await this.stage('on', '#head'); await this.wait(420);
    await this.stage('cls', '#keys', 'down'); await this.wait(130);
    await this.stage('on', '#panel'); await open(); await this.wait(130);
    await this.stage('cls', '#keys', 'down', false);
  }
  async leave(close) {
    await this.stage('on', '#cur', false); if (close) await this.run(close);
    await this.stage('on', '#head', false); await this.wait(300);
    await this.stage('on', '#panel', false); await this.wait(120);
  }
}

// ---------------------------------------------------------------- the scenes, each from bare desktop to bare desktop
const SCENES = {
  async hub(s) {
    await s.load('pulstia', 1000, 32, D.HUB_WIDTH, 862);
    await s.host(model => {
      window.__model = model;
      return m => {
        if (m.action !== 'toggle') return;
        model.toggles[m.id] = !model.toggles[m.id]; model.now = Date.now() / 1000;
        if (m.id === 'awake') { model.awakeSince = model.now; model.power = { awakeUntil: null }; }
        setTimeout(() => Pulse.set(model), 60);
      };
    }, structuredClone(HUB));
    await s.stage('line', s.t.open); await s.stage('on', '#intro');
    await s.wait(500); s.x = 1180; s.y = 420; await s.stage('cursor', s.x, s.y); await s.stage('on', '#cur');
    const n = await s.page.locator('#n').boundingBox();
    await s.to(n.x + 17, n.y + 14, 650); await s.down();
    await s.stage('on', '#n'); await s.stage('on', '#panel'); await s.run('Pulse.open(__model)'); await s.up();
    await s.wait(650);
    for (const id of ['clip', 'shot', 'layout']) await s.go(`[data-act=tool][data-id=${id}]`, id === 'clip' ? 480 : 260);
    await s.go('[data-act=tool] >> nth=3', 260); await s.go('[data-act=tool] >> nth=4', 260); await s.wait(350);
    await s.stage('line', s.t.quick);
    await s.click('[data-act=toggle][data-id=awake]', 560); await s.wait(550);
    await s.click('[data-act=toggle][data-id=mic]', 420); await s.wait(800);
    await s.stage('line', s.t.find); await s.go('[data-act=find]', 480); await s.down(); await s.up(); await s.wait(350);
    await s.type(s.t.find1, 170); await s.wait(1300);
    await s.stage('on', '#cur', false); await s.run('Pulse.close()'); await s.stage('on', '#n', false); await s.stage('on', '#intro', false);
    await s.wait(300); await s.stage('on', '#panel', false); await s.wait(150);
  },
  async pastia(s) {
    await s.load('clipboard', 270, 156, 1060, 660);
    const clip = { ...D.CLIP, now: NOW, items: D.CLIP.items.map(x => ({ ...x, t: NOW - (D.CLIP.now - x.t) })) };
    await s.tool('pastia', 'Pastia', s.t.pastia, ['⌃', 'V'], 1020, () => s.run(`Clip.open(${JSON.stringify(clip)})`));
    await s.wait(1000);
    for (let i = 0; i < 3; i++) await s.key('ArrowDown', 330);
    await s.wait(250); await s.type('github', 95); await s.wait(1100);
    await s.leave('Clip.close()');
  },
  async download(s) {
    await s.load('clipboard', 270, 156, 1060, 660);
    await s.host(o => m => {
      if (m.action === 'dlUrl') setTimeout(() => { dl.sheet.id = 'yt'; Clip.dlInfo({ ...o.info, id: 'yt' }); }, 750);
      if (m.action !== 'dlStart') return;
      const job = { id: 'a', state: 'running', title: o.info.title, thumb: o.info.thumb, percent: 0, speed: 38e6, total: 287e6, eta: 9 };
      const tick = () => {
        job.percent = Math.min(100, job.percent + 3.1); job.eta = Math.ceil((100 - job.percent) / 14);
        if (job.percent >= 100) Object.assign(job, { state: 'done', files: 1, name: job.title + '.mp4' }); else setTimeout(tick, 60);
        Clip.downloads({ jobs: [{ ...job }] });
      };
      tick();
    }, { info: { title: s.t.title, uploader: s.t.by, site: 'YouTube', duration: 1834, thumb: 'assets/saver/istanbul-preview.jpg', ffmpeg: true, subs: ['tr', 'en'], inList: false,
      heights: [{ height: 2160, size: 2.1e9, h264: false }, { height: 1440, size: 1.1e9, h264: false }, { height: 1080, size: 612e6, h264: true }, { height: 720, size: 301e6, h264: true }, { height: 480, size: 140e6, h264: true }], audioSize: 29e6 } });
    const clip = { ...D.CLIP, now: NOW, items: [], downloads: { ready: true, ffmpeg: true, jobs: [] } };
    await s.tool('indir', ...s.t.indir, ['⌃', '⌥', 'D'], 1020, () => s.run(`Clip.open(${JSON.stringify(clip)});Clip.openDownloads()`));
    await s.wait(650);
    await s.page.keyboard.insertText(LINK); await s.wait(420); await s.key('Enter', 1500);
    s.x = 1180; s.y = 860; await s.stage('cursor', s.x, s.y); await s.stage('on', '#cur');
    await s.click('[data-dl=q][data-q="1080"]', 620); await s.wait(300);
    await s.click('[data-dl=tog][data-k=trim]', 460); await s.wait(420);
    await s.go('.tr-track', 380, .01); await s.down(); await s.to(...await s.at('.tr-track', .2), 480); await s.up();
    await s.go('.tr-track', 420, .99); await s.down(); await s.to(...await s.at('.tr-track', .66), 520); await s.up(); await s.wait(250);
    await s.click('[data-dl=start]', 520); await s.to(1240, 846, 500); await s.wait(2300);
    await s.leave('Clip.close()');
  },
  async clipstia(s, desk) {
    const k = .8, X = 224, Y = 146, P = (x, y) => [X + x * k, Y + y * k];
    await s.load('shot', X, Y, 1440, 900, k, true);
    await s.run(`document.body.style.background='url(${desk}) 0 0/1440px 900px'`);
    await s.tool('clipstia', 'Clipstia', s.t.clipstia, ['⌘', '.'], 1152, () => s.panel.evaluate(([o, src]) => { Shot.begin(o); Shot.setSrc(src); }, [{ ...D.SHOT_INIT, mode: 'photo' }, desk]));
    s.x = 760; s.y = 520; await s.stage('cursor', s.x, s.y); await s.stage('on', '#cur'); await s.wait(500);
    await s.to(...P(245, 108), 560); await s.down(); await s.to(...P(1195, 756), 900); await s.up(); await s.wait(300);
    const drag = async (key, a, b, ms) => { await s.page.keyboard.press(key); await s.to(...P(...a), 420); await s.down(); await s.to(...P(...b), ms); await s.up(); await s.wait(130); };
    await drag('R', [823, 354], [1179, 566], 480);
    await drag('A', [1040, 204], [1040, 346], 380);
    await s.page.keyboard.press('T'); await s.to(...P(912, 176), 420); await s.down(); await s.up(); await s.type(s.lang === 'en' ? 'Let’s catch this one!' : 'Buna yetişelim!', 70);
    await s.key('Escape', 900);
    await s.leave();
  },
  async panestia(s) {
    await s.load('layouts', 310, 148, 980, 680);
    await s.host(() => m => { if (m.action === 'toggleTheme') window.__flip = 1; }, null);
    await s.tool('panestia', 'Panestia', s.t.panestia, ['⌃', 'Space'], 940, () => s.run(`Layouts.open(${JSON.stringify(D.LAYOUTS)})`));
    await s.wait(700);
    for (const k of ['ArrowLeft', 'ArrowDown', 'ArrowRight', 'ArrowRight', 'ArrowRight']) await s.key(k, 320);
    s.x = 1300; s.y = 420; await s.stage('cursor', s.x, s.y); await s.stage('on', '#cur');
    await s.click('#theme', 560); await s.theme('light'); await s.wait(1100);
    await s.leave('Layouts.close()');
  },
  async repostia(s) {
    await s.load('projects', 210, 146, 1180, 700); await s.theme('light'); await s.wait(0);
    const now = D.CLIP.now, shift = o => JSON.parse(JSON.stringify(o), (k, v) => ['t', 'ct', 'mtime', 'fetched'].includes(k) && v ? v + Math.round(NOW - now) : v);
    await s.tool('repostia', 'Repostia', s.t.repostia, ['⌃', '⇧', 'P'], 1140, () => s.panel.evaluate(([gh, p, log, wt]) => {
      const feed = path => { Projects.log(path, p.items.find(x => x.path === path).sha, log); if (path.endsWith('Nimbstia')) Projects.worktree(path, wt); };
      Projects.setGitHub(gh); Projects.open(p); feed(p.items[0].path);
      window.__host = m => { if (m.action === 'log' && m.path) setTimeout(() => feed(m.path), 60); };
    }, [shift(D.GH), shift(D.PROJECTS), shift(D.LOG), D.WT]));
    await s.wait(1100);
    for (let i = 0; i < 2; i++) await s.key('ArrowDown', 480);
    await s.wait(1000);
    await s.leave('Projects.close()');
  },
  async end(s) {
    await s.stage('theme', 'light'); await s.wait(0);
    await s.page.evaluate(t => { document.getElementById('fine').textContent = t; }, s.t.fine);
    await s.stage('on', '#saver'); await s.wait(2600);
    await s.stage('cls', '#saver', 'fin'); await s.wait(3400);
  },
};

async function film(browser, name, lang, desk, file) {
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: SCALE, colorScheme: 'dark' });
  const errs = []; page.on('pageerror', e => errs.push(e.message));
  page.setDefaultTimeout(4000);
  await page.clock.install({ time: START });
  await page.addInitScript(lang => {
    window.NB_LANG = lang; const h = { postMessage: m => window.__host?.(m) };
    window.webkit = { messageHandlers: new Proxy({}, { get: () => h }) };
  }, lang);
  await page.goto('file://' + path.join(__dirname, 'tour.html'));
  await page.evaluate(() => Promise.all([document.fonts.ready, ...[...document.images].filter(i => i.getAttribute('src')).map(i => i.decode())]).then(() => 0));
  await page.clock.pauseAt(new Date(START.getTime() + 60000));
  await page.evaluate(lang => { Stage.time(lang); document.documentElement.lang = lang; }, lang);
  const ff = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'image2pipe', '-framerate', FPS, '-c:v', 'mjpeg', '-i', '-', '-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '8', '-pix_fmt', 'yuv420p', file], { stdio: ['pipe', 'inherit', 'inherit'] });
  const done = new Promise((ok, no) => ff.on('close', c => c ? no(Error('ffmpeg ' + c)) : ok()));
  const take = new Take(page, lang, ff.stdin);
  try { await SCENES[name](take, desk); } finally { ff.stdin.end(); }
  await done; await page.close();
  console.log(`${lang} ${name}: ${(take.ms / 1000).toFixed(1)} s`);
  if (errs.length) throw Error(name + ': ' + errs.join('; '));
}

(async () => {
  const webp = /libwebp_anim/.test(execFileSync('ffmpeg', ['-v', 'error', '-encoders']));
  if (!only && !webp) execFileSync('img2webp', ['-version']); // say so now, not after the filming
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'nimbstia-tour-')); fs.mkdirSync(out, { recursive: true });
  const names = Object.keys(SCENES).filter(n => !only || only.includes(n)), jobs = langs.flatMap(l => names.map(n => [n, l]));
  const pg0 = await chromium.launch(), pg = await pg0.newPage({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 });
  const desk = {};
  for (const l of langs) {
    await pg.goto('file://' + path.join(__dirname, 'desktop.html') + '?lang=' + l, { waitUntil: 'load' }); await pg.evaluate(() => document.fonts.ready.then(() => 0));
    desk[l] = 'data:image/png;base64,' + (await pg.screenshot()).toString('base64');
  }
  await pg0.close();
  // one browser per worker: pages of one browser would wait for each other's screenshots
  await Promise.all(Array.from({ length: Math.min(jobs.length, Math.max(2, os.cpus().length)) }, async () => {
    const b = await chromium.launch();
    try { for (let j; (j = jobs.shift());) await film(b, j[0], j[1], desk[j[1]], path.join(tmp, `${j[1]}-${j[0]}.mp4`)); } finally { await b.close(); }
  }));
  const ff = (...a) => execFileSync('ffmpeg', ['-v', 'error', '-y', ...a], { stdio: 'inherit' });
  for (const lang of langs) {
    const list = path.join(tmp, lang + '.txt'), mp4 = path.join(out, `tour-${lang}.mp4`);
    fs.writeFileSync(list, names.map(n => `file '${lang}-${n}.mp4'\n`).join(''));
    ff('-f', 'concat', '-i', list, '-c:v', 'libx264', '-preset', 'slow', '-crf', '23', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', mp4);
    if (!only) { // README: the hub scene as a silent loop, and a still for readers who prefer reduced motion
      const base = path.join(out, `tour-${lang}`);
      const cut = ['-ss', '1', '-t', '9.2', '-i', mp4, '-vf', 'fps=15,scale=1200:-1:flags=lanczos'];
      if (webp) ff(...cut, '-c:v', 'libwebp_anim', '-quality', '74', '-compression_level', '6', '-loop', '0', base + '.webp');
      else { // Homebrew's ffmpeg has no WebP encoder; img2webp comes with its webp package
        const dir = fs.mkdtempSync(path.join(tmp, 'loop-')); ff(...cut, path.join(dir, '%04d.png'));
        execFileSync('img2webp', ['-loop', '0', '-lossy', '-q', '74', '-m', '6', '-d', '67', ...fs.readdirSync(dir).sort().map(f => path.join(dir, f)), '-o', base + '.webp']);
      }
      ff('-ss', '5', '-i', mp4, '-frames:v', '1', '-vf', 'scale=1600:-1:flags=lanczos', '-q:v', '3', base + '.jpg');
    }
    console.log(mp4, (fs.statSync(mp4).size / 1e6).toFixed(1) + ' MB');
  }
  fs.rmSync(tmp, { recursive: true });
})().catch(e => { console.error(e); process.exit(1); });
