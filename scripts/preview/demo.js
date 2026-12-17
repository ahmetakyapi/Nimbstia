// Demo data for the browser preview (same shape the Lua modules send). Nothing here is real.
const now = Math.floor(Date.now()/1000), DAY = 86400;
const ti = (id, text, ago, app, pinned) => ({ id, kind: 'text', text, t: now - ago, app, pinned: !!pinned, len: [...text].length, lines: text.split('\n').length, words: text.split(/\s+/).filter(Boolean).length });
exports.CLIP = { now, items: [
  ti('d1', "const total = cart.items.reduce(\n  (sum, { price, quantity }) => sum + price * quantity,\n  0\n);\n\nconsole.log(`Total: ${total.toFixed(2)} USD`);", 40, 'Visual Studio Code'),
  ti('d2', 'https://github.com/ahmetakyapi/Nimbstia', 260, 'Google Chrome', true),
  ti('d3', '#0A84FF', 950, 'Figma'),
  ti('d4', 'Release note: clipboard history now always shows the newest item first.', 2500, 'Notes'),
  ti('d5', '~/Projects/Nimbstia/README.md', 5600, 'Terminal'),
  ti('d6', 'hello@example.com', DAY + 3000, 'Mail'),
  ti('d7', '{\n  "name": "Nimbstia",\n  "version": "1.0.0",\n  "license": "MIT"\n}', DAY + 9000, 'Visual Studio Code'),
  ti('d8', '42.195', 2 * DAY + 400, 'Numbers'),
  ti('d9', 'Friday 2 pm · design review', 3 * DAY, 'Calendar'),
]};
const P = '/Users/demo/Projects/';
const proj = (name, o) => Object.assign(o, { name, path: P + name, mtime: o.ct });
exports.PROJECTS = { scanning: false, busy: { fetching: false, pullAll: false, pulling: [], fetched: now - 540 }, items: [
  proj('Nimbstia', { branch: 'main', sha: '4f2c9e1', ct: now - 600, subject: 'feat: menu bar status with VPN check', dirty: 3, ahead: 1, behind: 0 }),
  proj('website', { branch: 'main', sha: 'a91b3d0', ct: now - 5400, subject: 'docs: refresh landing copy', dirty: 0, ahead: 0, behind: 0 }),
  proj('api-server', { branch: 'feature/auth-refresh', sha: '77de210', ct: now - 9000, subject: 'fix: rotate refresh tokens', dirty: 5, ahead: 2, behind: 3 }),
  proj('mobile-app', { branch: 'develop', sha: 'c03f8aa', ct: now - DAY - 4000, subject: 'chore: bump SDK to 51', dirty: 0, ahead: 0, behind: 0 }),
  proj('design-system', { branch: 'main', sha: 'e5a7712', ct: now - DAY - 9000, subject: 'feat: new focus ring tokens', dirty: 1, ahead: 0, behind: 0 }),
  proj('api-server-pr42', { branch: null, sha: '9b0c4f2', ct: now - 3 * DAY, subject: 'review: pagination cursor', dirty: 0, worktree: true }),
  proj('data-pipeline', { branch: 'main', sha: '1d6e9ab', ct: now - 9 * DAY, subject: 'perf: batch writes', dirty: 0, ahead: 0, behind: 12 }),
  proj('docs', { branch: 'main', sha: 'f88a103', ct: now - 20 * DAY, subject: 'docs: install guide', dirty: 0, ahead: 0, behind: 0 }),
]};
exports.LOG = [
  { sha: '4f2c9e1', subject: 'feat: menu bar status with VPN check', author: 'Ahmet', mine: true, t: now - 600, files: 4, added: 86, deleted: 12 },
  { sha: 'b17a0c4', subject: 'fix: newest-first sort in clipboard history', author: 'Aylin', t: now - 7200, files: 2, added: 14, deleted: 9 },
  { sha: '0e92d5b', subject: 'feat: screenshot overlay with annotations', author: 'Ahmet', mine: true, t: now - DAY, files: 9, added: 412, deleted: 31 },
  { sha: '6ac3f10', subject: 'refactor: shared panel wrapper', author: 'Enes', t: now - 2 * DAY, files: 5, added: 120, deleted: 98 },
  { sha: 'd2b8e77', subject: 'chore: initial commit', author: 'Ahmet', mine: true, t: now - 3 * DAY, files: 12, added: 640, deleted: 0 },
];
// Uncommitted work of the first demo project (what `git diff HEAD --numstat` adds up to).
exports.WT = { files: 2, added: 38, deleted: 6, binary: 0, untracked: 1 };
const G = 'https://github.com';
exports.GH = { commits: 12, added: 1840, deleted: 412, prsToday: 2, updatedAgo: '1 dk önce', org: 'acme',
  opened: [{ owner: 'acme', repo: 'api-server', number: 233, title: 'feat: audit log for token refresh', author: 'ahmetakyapi', url: G }, { owner: 'acme', repo: 'website', number: 91, title: 'fix: hero image on small screens', author: 'ahmetakyapi', url: G }],
  commitList: [{ sha: '4f2c9e1', subject: 'feat: menu bar status with VPN check', repo: 'api-server', added: 214, deleted: 38, t: now - 600, url: G }, { sha: 'b17a0c4', subject: 'fix: newest-first sort in clipboard history', repo: 'website', added: 46, deleted: 12, t: now - 7200, url: G }],
  reviewCount: 5, review: [{ owner: 'acme', repo: 'api-server', number: 231, title: 'fix: rotate refresh tokens', author: 'selin', url: G }, { owner: 'acme', repo: 'design-system', number: 57, title: 'feat: new focus ring tokens', author: 'mert', url: G }, { owner: 'acme', repo: 'mobile-app', number: 412, title: 'chore: bump SDK to 51', author: 'deniz', url: G }],
  openCount: 2, open: [{ owner: 'ahmetakyapi', repo: 'Nimbstia', number: 14, title: 'feat: control center hub', author: 'ahmetakyapi', url: G }, { owner: 'acme', repo: 'website', number: 88, title: 'docs: refresh landing copy', author: 'ahmetakyapi', url: G, draft: true }] };
exports.HUB_WIDTH = 532;
exports.POP = { health: 'ok', status: { text: 'Her Şey Yolunda', tone: 'ok' },
  dev: { name: 'DEV', title: 'Office VPN', host: '10.0.0.10', status: 'Bağlı · 18 ms', checkedAgo: 'az önce', ms: 18, samples: [16,18,15,15,22,17,20,19,31,24,18,19,16,21,17,18,24,20,17,18] },
  vpn: { connected: true, since: Math.floor(Date.now() / 1000) - 4520 }, github: exports.GH, forti: false,
  ports: [{ instance: 101, port: 3000, cmd: 'node', folder: 'Nimbstia-site' }, { instance: 102, port: 5173, cmd: 'node', folder: 'design-system' }, { instance: 103, port: 8000, cmd: 'Python', folder: 'api-server' }],
  claude: { plan: 'Max', updatedAgo: '2 dk önce', limits: [{ label: 'Haftalık Limit', percent: 33, resets: 'Cumartesi 12:00', today: 7 }, { label: 'Oturum Limiti', percent: 71, resets: '14:20', fullAt: '13:40', perHour: 22 }],
    sessions: [{ name: 'Nimbstia docs', busy: true, url: 'https://claude.ai' }, { name: 'api-server', busy: true, url: 'https://claude.ai' }, { name: 'website', busy: false, url: 'https://claude.ai' }] },
  tools: [{ id: 'clip', name: 'Pastia', what: 'Pano', keys: '⌃V' }, { id: 'shot', name: 'Clipstia', what: 'Ekran Görüntüsü', keys: '⌃.' }, { id: 'layout', name: 'Panestia', what: 'Düzen', keys: '⌃Space' }, { id: 'repo', name: 'Repostia', what: 'Projeler', keys: '⌃⇧P' }, { id: 'text', name: 'Lexstia', what: 'Metin Oku', keys: '⌃⇧O' }, { id: 'dl', name: 'İndir', what: 'Video', keys: '⌃⌥D' }],
  toggles: { awake: true, mic: false, appearance: false }, awakeSince: Math.floor(Date.now() / 1000) - 5100, now: Math.floor(Date.now() / 1000),
  system: { cpu: 37, cores: 10, battery: { pct: 82, charging: false }, mem: 58, disk: 412, diskUsedGB: 582, diskUsed: 57 },
  diskCare: { at: now - 2 * DAY, free: 412e9, total: 994e9, reclaim: 9.8e9, possible: 16.4e9, everyDays: 7, lowGB: 20, items: [
    { id: 'npm', group: 'safe', kind: 'cache', title: 'npm Önbelleği', note: 'Paketler gerekince yeniden iner', bytes: 4.2e9, on: true },
    { id: 'xcode', group: 'safe', kind: 'cache', title: 'Xcode Derleme Artıkları', note: 'DerivedData: ilk derlemede yeniden oluşur', bytes: 3.1e9, on: true },
    { id: 'shipit', group: 'safe', kind: 'cache', title: 'Uygulama Güncelleme Artıkları', note: 'Güncelleme sonrası kalan eski kurulum dosyaları', bytes: 2.5e9, on: true },
    { id: 'chrome', group: 'safe', kind: 'cache', title: 'Chrome Önbelleği', note: 'Oturumlar ve geçmiş kalır; siteler ilk açılışta biraz yavaş yüklenir', bytes: 1.3e9, on: false },
    { id: 'deps:/x', group: 'review', kind: 'deps', title: 'design-system · node_modules', note: '60+ gündür dokunulmamış proje; npm install ile geri gelir', bytes: 0.9e9, on: false },
    { id: 'dl:/y', group: 'review', kind: 'trash', title: 'macOS-Installer.dmg', note: 'İndirilenler · 30+ gündür açılmadı; Çöp Kutusu\'na taşınır', bytes: 2.8e9, on: false },
    { id: 'bin', group: 'bin', kind: 'bin', title: 'Çöp Kutusu', note: 'Kalıcı olarak silinir, geri alınamaz', bytes: 1.6e9, on: false } ] },
  theme: 'auto', shortcuts: [{ keys: '⌃V', label: 'Pastia · Pano Geçmişi' }, { keys: '⌃.', label: 'Clipstia · Ekran Görüntüsü' }], errors: [] };
// layouts
const COLORS = { code: '#2f80ed', chrome: '#f2b100', claude: '#d97757', teams: '#6264a7', outlook: '#0f6cbd', whatsapp: '#25d366', terminal: '#7c7c88', win1: '#0a84ff', win2: '#8e5cf7' };
const NAMES = { code: 'VS Code', chrome: 'Chrome', claude: 'Claude', teams: 'Teams', outlook: 'Outlook', whatsapp: 'WhatsApp', terminal: 'Terminal', win1: 'Visual Studio Code', win2: 'Google Chrome' };
const apps = {}; for (const k in COLORS) apps[k] = { name: NAMES[k], color: COLORS[k], icon: false, running: k !== 'outlook' };
const cols = (a, b, r) => [{ app: a, rect: [0, 0, r, 1] }, { app: b, rect: [r, 0, 1 - r, 1] }];
const ms = (a, b, c, r) => [{ app: a, rect: [0, 0, r, 1] }, { app: b, rect: [r, 0, 1 - r, .5] }, { app: c, rect: [r, .5, 1 - r, .5] }];
const L = (id, group, name, cells, ratio, extra) => Object.assign({ id, group, name, cells, adjustable: ratio != null, ratio, custom: false, hideOthers: false }, extra);
// A single Claude quota, with no VPN or servers. Exercises the wide meter on a quiet Mac.
exports.SOLO = { ...exports.POP, status:{ text:'Claude %99', tone:'bad' }, dev:null, vpn:null, ports:[],
  claude:{ plan:'Ultra', updatedAgo:'44 dk önce', stale:true,
    limits:[{ label:'Haftalık Limit', percent:99, resets:'Bugün 11:59', today:24 }], sessions:[] },
  toggles:{ awake:false, mic:false },
  system:{ ...exports.POP.system, battery:{ pct:99, charging:true }, mem:72, disk:52, diskUsed:79, diskUsedGB:196 }
};

exports.LAYOUTS = { apps, aspect: 1.6, last: 'code', canUndo: true, win: { app: 'Visual Studio Code', key: 'code', title: 'Nimbstia — init.lua', icon: false },
  layouts: [L('browser', 'İki Uygulama', 'Tarayıcı Ağırlıklı', cols('code', 'chrome', .35), .35), L('pair', 'İki Uygulama', 'Son İki Pencere Yan Yana', cols('win1', 'win2', .5), .5), L('code', 'İki Uygulama', 'Kod Ağırlıklı', cols('code', 'chrome', .6), .6), L('half', 'İki Uygulama', 'Yarı Yarıya', cols('code', 'chrome', .5), .5), L('claude', 'İki Uygulama', 'Claude Yanında', cols('code', 'claude', .65), .65), L('terminal', 'İki Uygulama', 'Terminal Yanında', cols('code', 'terminal', .6), .6),
    L('dev', 'Üç Uygulama', 'Geliştirme', ms('code', 'chrome', 'terminal', .5), .5), L('ai', 'Üç Uygulama', 'Kod · Tarayıcı · Claude', [{ app: 'code', rect: [0, 0, .42, 1] }, { app: 'chrome', rect: [.42, 0, .32, 1] }, { app: 'claude', rect: [.74, 0, .26, 1] }], .42), L('comms', 'Üç Uygulama', 'İletişim', ms('outlook', 'teams', 'whatsapp', .5), .5),
    L('focusCode', 'Odak', 'Odak: VS Code', [{ app: 'code', rect: [.08, .04, .84, .92] }], null, { hideOthers: true }), L('focusChrome', 'Odak', 'Odak: Chrome', [{ app: 'chrome', rect: [.08, .04, .84, .92] }], null, { hideOthers: true })],
  actions: [['left', 'Sol Yarı', [0, 0, .5, 1]], ['right', 'Sağ Yarı', [.5, 0, .5, 1]], ['top', 'Üst Yarı', [0, 0, 1, .5]], ['bottom', 'Alt Yarı', [0, .5, 1, .5]], ['max', 'Tam Ekran', [0, 0, 1, 1]], ['center', 'Ortala', [.15, .08, .7, .84]], ['l3', 'Sol Üçte Bir', [0, 0, 1 / 3, 1]], ['c3', 'Orta Üçte Bir', [1 / 3, 0, 1 / 3, 1]], ['r3', 'Sağ Üçte Bir', [2 / 3, 0, 1 / 3, 1]], ['l23', 'Sol Üçte İki', [0, 0, 2 / 3, 1]], ['r23', 'Sağ Üçte İki', [1 / 3, 0, 2 / 3, 1]], ['tl', 'Sol Üst', [0, 0, .5, .5]], ['tr', 'Sağ Üst', [.5, 0, .5, .5]], ['bl', 'Sol Alt', [0, .5, .5, .5]], ['br', 'Sağ Alt', [.5, .5, .5, .5]]].map(([id, name, rect]) => ({ id, name, rect, nextScreen: false })) };
// hub: the shortcut registry (keys.lua Keys.list()) and the battery detail (status.lua fetchBattery)
const SYM = { ctrl: '⌃', alt: '⌥', shift: '⇧', cmd: '⌘' }, KN = { space: 'Space', return: '↩', left: '←', right: '→', up: '↑', down: '↓' };
const disp = s => s ? s.split('+').map(p => SYM[p] || KN[p] || (p.length === 1 ? p.toUpperCase() : p)).join('') : '';
const K = (id, group, label, def, cur, note) => { const spec = cur === undefined ? def : cur; return { id, group, label, spec, keys: disp(spec), default: def, defaultKeys: disp(def), isDefault: spec === def, note }; };
exports.POP.keys = [
  K('pastia', 'Araçlar', 'Pastia · Pano Geçmişi', 'ctrl+v'),
  K('panestia', 'Araçlar', 'Panestia · Pencere Düzenleri', 'ctrl+space', undefined, "macOS giriş kaynağı kısayolu: Klavye Ayarları'nda kapatılmalı"),
  K('clipstia', 'Araçlar', 'Clipstia · Ekran Görüntüsü (⌘S Kaydet, ⌃C Kopyala)', 'cmd+.'),
  K('clipstiaAlt', 'Araçlar', 'Clipstia · İkinci Kısayol', 'ctrl+.'),
  K('rec', 'Araçlar', 'Ekran Kaydı · Başlat / Durdur', false, 'ctrl+shift+r'),
  K('repostia', 'Araçlar', 'Repostia · Projeler', 'ctrl+shift+p'),
  K('lexstia', 'Araçlar', 'Lexstia · Ekrandan Metin Oku', 'ctrl+shift+o'),
  K('twistia', 'Araçlar', 'Twistia · Metni Dönüştür (JSON, Base64, Tarih…)', 'ctrl+alt+t'),
  K('snipstia', 'Araçlar', 'Snipstia · Şablon Seç (ya da ;anahtar)', 'ctrl+alt+s'),
  K('jira', 'Araçlar', 'Jira Anahtarını Aç', 'ctrl+alt+j', false),
  K('snapLeft', 'Pencereler', 'Sola Yasla (Tekrar Bas: ⅓ · ⅔)', 'ctrl+alt+left'),
  K('snapRight', 'Pencereler', 'Sağa Yasla (Tekrar Bas: ⅓ · ⅔)', 'ctrl+alt+right'),
  K('snapTop', 'Pencereler', 'Üst Yarı', 'ctrl+alt+up'),
  K('snapBottom', 'Pencereler', 'Alt Yarı', 'ctrl+alt+down'),
  K('snapFull', 'Pencereler', 'Tam Ekran', 'ctrl+alt+return'),
  K('snapCenter', 'Pencereler', 'Ortala', 'ctrl+alt+c'),
  K('snapUndo', 'Pencereler', 'Son Yerleşimi Geri Al', 'ctrl+alt+z'),
  K('screenNext', 'Pencereler', 'Sonraki Ekrana Taşı', 'ctrl+alt+cmd+right'),
  K('screenPrev', 'Pencereler', 'Önceki Ekrana Taşı', 'ctrl+alt+cmd+left'),
  ...[['vscode', 'VS Code', 'v'], ['chrome', 'Chrome', 'c'], ['claude', 'Claude', 'a'], ['teams', 'Teams', 't'], ['terminal', 'Terminal', 'x'], ['outlook', 'Outlook', 'o'], ['whatsapp', 'WhatsApp', 'w'], ['github', 'GitHub Desktop', 'g'], ['finder', 'Finder', 'f']]
    .map(([id, n, k]) => K('app.' + id, 'Uygulamalar', 'Hopstia · ' + n, 'ctrl+alt+cmd+' + k)),
  K('quitHold', 'Sistem', '@ Yazar (Basılı Tut: Uygulamayı Kapatır)', 'cmd+q'),
  K('lock', 'Sistem', 'Ekranı Kilitle', 'cmd+l'),
  K('lockAlt', 'Sistem', 'Ekranı Kilitle · İkinci Kısayol', 'ctrl+cmd+l'),
  K('awake', 'Sistem', "Pulstia · Mac'i Uyanık Tut", 'ctrl+alt+k'),
  K('mic', 'Sistem', 'Pulstia · Mikrofonu Kapat / Aç', 'ctrl+alt+m'),
];
exports.KEY_CONFLICT = { id: 'pastia', spec: 'ctrl+space', keys: '⌃Space', conflict: { id: 'panestia', label: 'Panestia · Pencere Düzenleri' } };
// app icons: plain squircles so the preview needs no real app bundles
const ico = c => 'data:image/svg+xml;utf8,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect x="4" y="4" width="56" height="56" rx="14" fill="${c}"/><circle cx="32" cy="32" r="12" fill="#fff" fill-opacity=".85"/></svg>`);
const APPS_E = [{ name: 'Google Chrome', power: 29.9, icon: ico('#f2b100') }, { name: 'Code', power: 14.6, icon: ico('#2f80ed') }, { name: 'kernel_task', power: 11.2 },
  { name: 'Microsoft Teams', power: 8.4, icon: ico('#6264a7') }, { name: 'WindowServer', power: 6.1 }, { name: 'Claude', power: 3.2, icon: ico('#d97757') }, { name: 'Spotify', power: 1.4, icon: ico('#1db954') }];
exports.BATT = { pct: 82, source: 'battery', charging: false, charged: false, remaining: 252, cycles: 187, health: 91, watts: -8.4, temp: 30.1,
  adapterW: null, unpluggedAt: now - 5100, bootAt: now - 3 * DAY - 4 * 3600, wokeAt: now - 6 * 3600 - 720, now, apps: APPS_E };
exports.BATT_DESKTOP = { none: true, bootAt: now - 9 * DAY - 2 * 3600, wokeAt: now - 3 * 3600, now, apps: APPS_E.slice(0, 5) };
// Clipstia video editor (rec.html): a real 7.5 s movie made in the page from the demo desktop. The report
// window is "recorded" with a few UI reactions at the click moments; clicks and pointer samples are what
// rec.lua's eventtap would log (rect units, seconds); like rec.lua's data they line up with the movie by its end (span).
exports.REC_DEMO = `async function (desk) {
  const img = new Image(); img.src = desk; await img.decode();
  const W = 1424, H = 972, k = W / 950, D = 7.5, LAG = 0;
  const c = document.createElement('canvas'); c.width = W; c.height = H;
  const x = c.getContext('2d');
  const P = (X, Y) => ({ x: (X - 245) / 950, y: (Y - 108) / 648 });
  const clicks = [{ t: 1.6, ...P(320, 210) }, { t: 3.6, ...P(1010, 480) }, { t: 4.4, ...P(1012, 470) }, { t: 6.0, ...P(1050, 268) }];
  const way = [{ t: 0, ...P(700, 560) }, { t: 1.45, ...P(320, 210) }, { t: 2.2, ...P(360, 260) }, { t: 3.45, ...P(1010, 480) }, { t: 4.3, ...P(1012, 470) }, { t: 5.85, ...P(1050, 268) }, { t: 7.5, ...P(900, 520) }];
  const sm = t => t * t * (3 - 2 * t);
  const at = t => { for (let i = 1; i < way.length; i++) if (t <= way[i].t) { const a = way[i - 1], b = way[i], q = sm((t - a.t) / (b.t - a.t)); return { x: a.x + (b.x - a.x) * q, y: a.y + (b.y - a.y) * q }; } return way[way.length - 1]; };
  const moves = []; for (let t = 0; t <= D; t += 1 / 15) { const p = at(t); moves.push({ t: +(t + LAG).toFixed(3), x: +p.x.toFixed(4), y: +p.y.toFixed(4) }); }
  const rr = (X, Y, w, h, r) => { x.beginPath(); x.roundRect(X, Y, w, h, r); };
  const S = v => v * k, X = v => (v - 245) * k, Y = v => (v - 108) * k;
  function frame(t) {
    x.drawImage(img, 245, 108, 950, 648, 0, 0, W, H);
    if (t > 1.6) { x.fillStyle = 'rgba(14,165,233,.14)'; rr(X(257), Y(195), S(210), S(30), S(8)); x.fill(); }
    if (t > 3.6) { const a = Math.min(1, (t - 3.6) / .25); x.globalAlpha = a; x.fillStyle = 'rgba(17,19,28,.92)'; rr(X(955), Y(352) - S(8) * (1 - a), S(112), S(34), S(9)); x.fill();
      x.fillStyle = '#fff'; x.font = '600 ' + S(14) + 'px Geist, sans-serif'; x.fillText('$31,420 · Sat', X(966), Y(374)); x.globalAlpha = 1; }
    if (t > 4.4) { x.fillStyle = 'rgba(255,255,255,.18)'; rr(X(978), Y(397), S(65), S(272), S(6)); x.fill(); }
    if (t > 6.0) { x.strokeStyle = '#0ea5e9'; x.lineWidth = S(2.5); rr(X(953), Y(214), S(206), S(112), S(12)); x.stroke(); }
    const live = .5 + .5 * Math.sin(t * 4); x.fillStyle = 'rgba(34,197,94,' + (.35 + .65 * live) + ')'; x.beginPath(); x.arc(X(1170), Y(150), S(5), 0, 7); x.fill();
  }
  frame(0);
  // fragmented MP4 (VP9) with frequent keyframes: seekable like a real .mov, which a MediaRecorder WebM is not
  const mime = MediaRecorder.isTypeSupported('video/mp4;codecs=vp9') ? 'video/mp4;codecs=vp9' : 'video/webm;codecs=vp8';
  const st = c.captureStream(30), mr = new MediaRecorder(st, { mimeType: mime, videoBitsPerSecond: 8e6, videoKeyFrameIntervalDuration: 250 }), parts = [];
  mr.ondataavailable = e => e.data.size && parts.push(e.data);
  const done = new Promise(r => mr.onstop = r);
  mr.start(250);
  const t0 = performance.now();
  await new Promise(res => { (function tick() { const t = (performance.now() - t0) / 1000; frame(Math.min(t, D)); if (t >= D) { mr.stop(); res(); } else requestAnimationFrame(tick); })(); });
  await done;
  const src = URL.createObjectURL(new Blob(parts, { type: mime.split(';')[0] }));
  return { src, w: 950, h: 648, scale: 1.5, span: D + LAG, mic: false, cursorBaked: false, gif: true,
    clicks: clicks.map(c => ({ t: +(c.t + LAG).toFixed(3), x: +c.x.toFixed(4), y: +c.y.toFixed(4), b: 1 })), moves };
}`;
// Clipstia capture settings as shot.lua sends them (Shot.begin) and the window frames of desktop.html.
exports.SHOT_INIT = { w: 1440, h: 900, hint: false, video: true, mode: 'video', rec: { mic: false, cursor: false, countdown: true, fmt: 'mp4' },
  shape: 'area', direct: false, gif: true, stopKeys: '⌘.', dirs: { photo: '~/Documents/Screenshots', video: '~/Movies/Nimbstia' } };
exports.SHOT_WINS = [{ x: 245, y: 108, w: 950, h: 648, app: 'Report', title: 'Weekly Report' }, { x: 0, y: 0, w: 1440, h: 28, app: 'Menu Bar', title: '' }];
// Pastia Videolar: recordings as clipboard.lua lists them; posters and scrub strips are cut in the page
// from the demo desktop (clipboard.lua sends file URLs of ffmpeg/qlmanage thumbnails instead).
const vid = (name, ago, size, dur, w, h, mask) => ({ id: 'vid:' + name, name, ext: name.split('.').pop(), t: now - ago, size, dir: '~/Movies/Nimbstia', dur, w, h, mask: mask || 'none' });
exports.VIDEOS = [
  vid('Kayıt 2026-12-11 14.02.11.mov', 300, 18.4e6, 42.5, 1900, 1296),
  vid('Kayıt 2026-12-11 11.40.52.mp4', 9800, 6.1e6, 12.2, 1424, 972),
  vid('Ürün Turu.mov', 12600, 92.7e6, 214, 2880, 1800),
  vid('Kayıt 2026-12-10 18.21.07.mov', DAY + 2400, 3.2e6, 8.4, 840, 840, 'circle'),
  vid('Hata Adımları.gif', DAY + 8200, 2.4e6, 6.1, 960, 640),
  vid('Kayıt 2026-12-08 09.12.44.mov', 3 * DAY, 41.9e6, 95, 1920, 1080),
];
exports.VIDEO_DEMO = `function (desk, vids, open) {
  return new Promise(res => { const img = new Image(); img.onload = () => {
    const crops = [[245,108,950,648],[600,200,420,286],[0,0,1440,900],[470,200,420,420],[245,108,700,466],[300,300,800,450]];
    const cut = (r, w, h, dx) => { const c = document.createElement('canvas'); c.width = w; c.height = h; const x = c.getContext('2d');
      const s = Math.max(w / r[2], h / r[3]); x.drawImage(img, r[0] + dx, r[1], r[2], r[3], (w - r[2] * s) / 2, (h - r[3] * s) / 2, r[2] * s, r[3] * s); return c; };
    const th = {};
    vids.forEach((v, i) => { const r = crops[i % crops.length], ph = Math.round(480 * r[3] / r[2]);
      const s = document.createElement('canvas'); s.width = 2400; s.height = Math.round(240 * r[3] / r[2]);
      for (let k = 0; k < 10; k++) s.getContext('2d').drawImage(cut(r, 240, s.height, k * 14), k * 240, 0);
      th[v.id] = { p: cut(r, 480, ph, 0).toDataURL('image/jpeg', .85), s: s.toDataURL('image/jpeg', .7), n: 10, dur: v.dur, w: v.w, h: v.h }; });
    Clip.setItems(Object.assign({}, window.__clip, { videos: vids, recDir: '~/Movies/Nimbstia' })); Clip.open();
    Clip.openVideos(open ? { id: vids[0].id } : null); Clip.videoThumbs(th); res(); }; img.src = desk; });
}`;
// Clipstia recording HUD (rec.hud.html): the control pill while recording and the card after stop.
exports.REC_PILL = { state: 'recording', elapsed: 74, max: 1800, keys: '⌘.', mic: true, mask: false };
exports.REC_PILL_PAUSED = Object.assign({}, exports.REC_PILL, { state: 'paused', elapsed: 131 });
exports.REC_PILL_SAVING = Object.assign({}, exports.REC_PILL, { state: 'saving', elapsed: 131 });
exports.REC_PILL_LATE = Object.assign({}, exports.REC_PILL, { elapsed: 1752 });
// what rec.lua's showFail sends when no segment had a movie
exports.REC_FAIL = { title: 'Kayıt Kaydedilemedi', text: 'Film dosyası boş kaldı. Ayrıntılar günlükte.', log: '~/.hammerspoon/clipdata/rec/last.log', life: 30 };
exports.REC_CARD = { name: 'Kayıt 2026-12-11 14.02.11.mov', path: '/Users/demo/Movies/Nimbstia/Kayıt 2026-12-11 14.02.11.mov', dir: '~/Movies/Nimbstia',
  dur: 42.5, size: 18.4e6, w: 1900, h: 1296, mask: false, life: 16 };

// Fixtures for the native WebKit smoke test.
if (require.main === module) process.stdout.write(JSON.stringify(exports));
