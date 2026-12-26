// Browser preview of every Nimbstia panel with demo data: no Mac, no Hammerspoon needed.
//   npm i -D playwright && npx playwright install chromium   (once)
//   node scripts/preview/shoot.js [outdir] [panel...]        -> <outdir>/<panel>-<light|dark>.png
//   node scripts/preview/shoot.js --readme [panel...]        -> regenerates assets/screens/*.webp + hero
// Panels: clipboard projects layouts pulstia shot shot-video shot-dock rec rec-pill rec-card clipboard-videos (and the working states below: rec-pill-paused, rec-pill-saving, rec-pill-discard, rec-fail…). The webkit message bridge is stubbed; messages a
// panel posts are collected in window.__msgs. Pages load theme.css straight from the repo.
const path = require('path'), fs = require('fs');
const { chromium } = require('playwright');
const D = require('./demo.js');
const ROOT = path.resolve(__dirname, '../..');
//   --lang en (anywhere in the arguments) renders the English interface; --readme defaults to English. Add --lang tr for the Turkish edition.
const argv = process.argv.slice(2), li = argv.indexOf('--lang');
const args = li >= 0 ? argv.filter((_, i) => i !== li && i !== li + 1) : argv, readme = args[0] === '--readme';
const lang = li >= 0 ? (argv[li + 1] || 'tr') : (readme ? 'en' : 'tr');
const turkish = readme && lang === 'tr';
const out = readme ? path.join(ROOT, 'assets/screens', turkish ? 'tr' : '') : (args[0] || path.join(__dirname, 'out'));
const only = args.slice(1);
const scale = (readme && !turkish) || process.env.SCALE === '2' ? 2 : 1;

// The Clipstia demo: select the planner window of desktop.html, then circle the ferry and frame its ticket.
const WIN = { x: 245, y: 108, w: 950, h: 648 };
const rel = (x, y) => [(x - WIN.x) / WIN.w, (y - WIN.y) / WIN.h];
const RED = '#ff3b30';
const OBJS = [
  { t: 'ellipse', a: rel(772, 250), b: rel(886, 306), color: RED, w: 4 },
  { t: 'num', at: rel(780, 256), n: 1, color: RED, r: 14 },
  { t: 'text', at: rel(906, 160), text: lang === 'en' ? 'Let’s catch this one!' : 'Buna yetişelim!', color: RED, fs: 25 },
  { t: 'arrow', a: rel(1040, 200), b: rel(1040, 346), color: RED, w: 4 },
  { t: 'rect', a: rel(823, 354), b: rel(1179, 566), color: RED, w: 4 },
  { t: 'num', at: rel(823, 354), n: 2, color: RED, r: 14 },
];

const LONG = lang === 'en' ? 'A very long project and file name example ' : 'Çok uzun bir proje ve dosya adı örneği ';
const find = q => `(e=>{e.value=${JSON.stringify(q)};e.dispatchEvent(new Event('input',{bubbles:true}))})(document.getElementById('q'))`;
const clipH = (o, more) => ({ readme: false, page: 'clipboard', w: 1060, h: 660, run: `Clip.open(${JSON.stringify({ ...D.CLIP, ...o })});${more || ''}` });
const projH = (o, more) => ({ readme: false, page: 'projects', w: 1180, h: 700, run: `Projects.open(${JSON.stringify({ ...D.PROJECTS, ...o })});${more || ''}` });
const hubH = (o, h = 1080) => ({ readme: false, page: 'pulstia', w: D.HUB_WIDTH, h, fit: h > 700, run: `Pulse.open(${JSON.stringify({ ...D.POP, ...o })})` });
const HARD = {
  'clipboard-empty': clipH({ items: [], videos: [] }),
  'clipboard-one': clipH({ items: [{ ...D.CLIP.items[3], text: 'ok', len: 2, lines: 1, words: 1 }] }),
  'clipboard-long': clipH({ items: D.CLIP.items.map((x, i) => i % 2 ? x : { ...x, text: (LONG.repeat(3) + '\n').repeat(i ? 1 : 60), lines: i ? 1 : 60, app: LONG }) }),
  'clipboard-unpinned': clipH({}, 'Clip.stay(false);'),
  'clipboard-none': clipH({}, find('zzqx')),
  'projects-empty': projH({ items: [], busy: {} }),
  'projects-scan': projH({ items: [], busy: {}, scanning: true }),
  'projects-long': projH({ items: D.PROJECTS.items.map(p => ({ ...p, name: p.name + '-with-a-very-long-repository-name-indeed', branch: 'feature/TICKET-12345-a-really-long-branch-name', subject: LONG.repeat(3) })) }),
  'projects-oldstats': projH({}, `Projects.setGitHub(${JSON.stringify({ ...D.GH, old: true, updatedAgo: '3 sa önce', error: 'timeout' })})`),
  'projects-none': projH({}, find('zzqx')),
  'layouts-none': { readme: false, page: 'layouts', w: 980, h: 680, run: `Layouts.open(${JSON.stringify(D.LAYOUTS)});${find('zzqx')}` },
  'pulstia-min': hubH({ dev: null, vpn: null, claude: null, ports: [] }),
  'pulstia-noclaude': hubH({ claude: { limits: [], sessions: [] } }),
  'pulstia-long': hubH({ dev: { ...D.POP.dev, title: LONG, host: 'build-server-01.internal.example.com' }, claude: { ...D.POP.claude, plan: 'Enterprise' } }),
  'pulstia-short': hubH({}, 640),
  'pulstia-solo-stale': hubH({ ...D.SOLO, claude: { plan: 'Ultra', updatedAgo: '13 gün önce', stale: true, limits: [{ label: 'Haftalık Limit', percent: 0, reset: true }], sessions: [{ name: 'Nimbstia', busy: true }] } }),
  'pulstia-solo-fresh': hubH({ ...D.SOLO, claude: { plan: 'Ultra', updatedAgo: '34 sn önce', limits: [{ label: 'Haftalık Limit', percent: 3, resets: 'Cumartesi 12:00' }], sessions: [{ name: 'Nimbstia', busy: true }, { name: 'api-server', busy: true }] } }),
};
const PANELS = {
  clipboard: { w: 1060, h: 660, run: `Clip.open(${JSON.stringify(D.CLIP)});` },
  projects: { w: 1180, h: 700, run: `Projects.setGitHub(${JSON.stringify(D.GH)});Projects.open(${JSON.stringify(D.PROJECTS)});Projects.log('/Users/demo/Projects/Nimbstia','4f2c9e1',${JSON.stringify(D.LOG)});Projects.worktree('/Users/demo/Projects/Nimbstia',${JSON.stringify(D.WT)});` },
  layouts: { w: 980, h: 680, run: `Layouts.open(${JSON.stringify(D.LAYOUTS)});` },
  pulstia: { w: D.HUB_WIDTH, h: 1080, file: 'popover', run: `Pulse.open(${JSON.stringify(D.POP)});`, fit: true },
  shot: { w: 1440, h: 900, file: 'screenshot', desktop: true, clip: { x: 205, y: 68, width: 1060, height: 740 },
    run: `Shot.begin({w:1440,h:900,hint:false});Shot.setSrc(__desk);setTimeout(()=>Shot.test(${JSON.stringify(WIN)},{objs:${JSON.stringify(OBJS)}}),300);` },
  // hub sub views: the shortcut manager (normal, capturing, conflict) and the battery detail
  'pulstia-solo': { page: 'pulstia', w: D.HUB_WIDTH, h: 920, fit: true, run: `Pulse.open(${JSON.stringify(D.SOLO)});` },
  'pulstia-art': { page:'pulstia', w:D.HUB_WIDTH, h:940, fit:true, run:`Pulse.open({...${JSON.stringify(D.SOLO)},power:{style:'aurora',matchHub:true}});` },
  'pulstia-saver': { page:'pulstia', w:D.HUB_WIDTH, h:980, fit:true, run:`Pulse.open({...${JSON.stringify(D.SOLO)},power:{style:'moonsea',matchHub:true}});document.querySelector('[data-act=power][data-id=saver]').click();` },
  'pulstia-awake': { page:'pulstia', w:D.HUB_WIDTH, h:940, fit:true, run:`Pulse.open({...${JSON.stringify(D.POP)},awakeSince:Date.now()/1000-1500,power:{awakeUntil:Date.now()/1000+2700}});document.querySelector('[data-act=power][data-id=awake]').click();` },
  // search: the whole list, and a query typed on the home screen
  'pulstia-find': { readme: false, page: 'pulstia', w: D.HUB_WIDTH, h: 1080, fit: true, run: `Pulse.open(${JSON.stringify(D.POP)});openFind();` },
  'pulstia-find-query': { readme: false, page: 'pulstia', w: D.HUB_WIDTH, h: 1080, fit: true, run: `Pulse.open(${JSON.stringify(D.POP)});openFind('ek');` },
  'pulstia-keys': { page: 'pulstia', w: D.HUB_WIDTH, h: 1080, fit: true, run: `Pulse.open(${JSON.stringify(D.POP)});Pulse.go('keys');` },
  'pulstia-keys-capture': { page: 'pulstia', w: D.HUB_WIDTH, h: 1080, fit: true, run: `Pulse.open(${JSON.stringify(D.POP)});Pulse.go('keys');document.querySelector('[data-act="kcap"][data-id="clipstia"]').click();` },
  'pulstia-keys-conflict': { page: 'pulstia', w: D.HUB_WIDTH, h: 1080, fit: true, run: `Pulse.open(${JSON.stringify(D.POP)});Pulse.go('keys');Pulse.keyResult(${JSON.stringify(D.KEY_CONFLICT)});` },
  'pulstia-disk': { page: 'pulstia', w: D.HUB_WIDTH, h: 1080, fit: true, run: `Pulse.open(${JSON.stringify(D.POP)});Pulse.go('disk');` },
  'pulstia-battery': { page: 'pulstia', w: D.HUB_WIDTH, h: 1080, fit: true, run: `Pulse.open(${JSON.stringify(D.POP)});Pulse.go('battery');Pulse.setBattery(${JSON.stringify(D.BATT)});` },
  'pulstia-battery-desktop': { page: 'pulstia', w: D.HUB_WIDTH, h: 1080, fit: true, run: `Pulse.open(${JSON.stringify(D.POP)});Pulse.go('battery');Pulse.setBattery(${JSON.stringify(D.BATT_DESKTOP)});` },
  // Clipstia in video mode: the same selection, the recording bar under it (rec.lua takes over from here).
  'shot-video': { readme: false, page: 'shot', w: 1440, h: 900, desktop: true, clip: { x: 165, y: 68, width: 1140, height: 832 },
    run: `Shot.begin(${JSON.stringify(D.SHOT_INIT)});Shot.setSrc(__desk);setTimeout(()=>Shot.test(${JSON.stringify(WIN)},{objs:[]}),300);` },
  // the video editor on a real in-page movie (demo.js REC_DEMO), paused inside the second zoom
  rec: { readme: false, w: 1212, h: 792, desktop: true, run: `(${D.REC_DEMO})(__desk).then(o=>Rec.load(o))`, wait: 'window.__recReady === true',
    after: 'Rec.seek(4.5);Rec.select({zoom:1})' },
  // the look tab, a frame just after a click (ripple), on a darker background preset
  'rec-look': { readme: false, page: 'rec', w: 1212, h: 792, desktop: true, run: `(${D.REC_DEMO})(__desk).then(o=>Rec.load(o))`, wait: 'window.__recReady === true',
    after: "var k=Rec.state().clicks;Rec.seek((k[1]||k[0]||{t:2}).t+.12);Rec.select({tab:'look'});document.querySelector('#bgs [data-id=night]').click()" },
  'rec-close': { readme: false, page: 'rec', w: 1212, h: 792, desktop: true, run: `(${D.REC_DEMO})(__desk).then(o=>Rec.load(o))`, wait: 'window.__recReady === true',
    after: "Rec.seek(1.2);Rec.sheet('close')" },
  'rec-export': { readme: false, page: 'rec', w: 1212, h: 792, desktop: true, run: `(${D.REC_DEMO})(__desk).then(o=>Rec.load(o))`, wait: 'window.__recReady === true',
    after: "Rec.seek(4.5);Rec.sheet('export')" },
  'rec-saved': { readme: false, page: 'rec', w: 1212, h: 792, desktop: true, run: `(${D.REC_DEMO})(__desk).then(o=>Rec.load(o))`, wait: 'window.__recReady === true',
    after: "Rec.saved({name:'Ekran Kaydı 2026-12-26 12.38.40.mp4',path:'/x.mp4'})" },
  // no selection yet: the dock holds the switch, the capture modes, Doğrudan Al, the defaults and the keycaps
  'shot-dock': { readme: false, page: 'shot', w: 1440, h: 900, desktop: true,
    run: `Shot.begin(${JSON.stringify(Object.assign({}, D.SHOT_INIT, { mode: 'photo' }))});Shot.setSrc(__desk);` },
  'shot-dock-video': { readme: false, page: 'shot', w: 1440, h: 900, desktop: true,
    run: `Shot.begin(${JSON.stringify(D.SHOT_INIT)});Shot.setSrc(__desk);` },
  // capture modes: window (the report window lit under the pointer), square, circle, full screen (video)
  'shot-window': { readme: false, page: 'shot', w: 1440, h: 900, desktop: true,
    run: `Shot.begin(${JSON.stringify(Object.assign({}, D.SHOT_INIT, { mode: 'photo', shape: 'window' }))});Shot.setSrc(__desk);Shot.setWins(${JSON.stringify(D.SHOT_WINS)});document.elementFromPoint(640,420).dispatchEvent(new MouseEvent('mousemove',{clientX:640,clientY:420,bubbles:true}));` },
  'shot-square': { readme: false, page: 'shot', w: 1440, h: 900, desktop: true, clip: { x: 205, y: 68, width: 1060, height: 780 },
    run: `Shot.begin(${JSON.stringify(Object.assign({}, D.SHOT_INIT, { mode: 'photo', shape: 'square' }))});Shot.setSrc(__desk);setTimeout(()=>Shot.test({x:470,y:200,w:420,h:420},{objs:[]}),300);` },
  'shot-circle': { readme: false, page: 'shot', w: 1440, h: 900, desktop: true, clip: { x: 205, y: 68, width: 1060, height: 780 },
    run: `Shot.begin(${JSON.stringify(Object.assign({}, D.SHOT_INIT, { mode: 'photo', shape: 'circle' }))});Shot.setSrc(__desk);setTimeout(()=>Shot.test({x:470,y:200,w:420,h:420},{objs:[]}),300);` },
  'shot-circle-video': { readme: false, page: 'shot', w: 1440, h: 900, desktop: true, clip: { x: 165, y: 68, width: 1140, height: 832 },
    run: `Shot.begin(${JSON.stringify(Object.assign({}, D.SHOT_INIT, { shape: 'circle' }))});Shot.setSrc(__desk);setTimeout(()=>Shot.test({x:470,y:200,w:420,h:420},{objs:[]}),300);` },
  'shot-full-video': { readme: false, page: 'shot', w: 1440, h: 900, desktop: true,
    run: `Shot.begin(${JSON.stringify(Object.assign({}, D.SHOT_INIT, { shape: 'full' }))});Shot.setSrc(__desk);` },
  // the recording HUD (rec.hud.html, own borderless windows): the control pill and the card after stop
  // pill states: recording (with a tooltip), paused, saving, the discard question, the last minute; the failure note
  'rec-pill': { readme: false, page: 'rec.hud', query: '?view=pill', w: 520, h: 100, run: `Hud.pill(${JSON.stringify(D.REC_PILL)})`, after: "Hud.tip('#stop')" },
  'rec-pill-paused': { readme: false, page: 'rec.hud', query: '?view=pill', w: 520, h: 100, run: `Hud.pill(${JSON.stringify(D.REC_PILL_PAUSED)})`, after: "Hud.tip('#resume')" },
  'rec-pill-saving': { readme: false, page: 'rec.hud', query: '?view=pill', w: 520, h: 100, run: `Hud.pill(${JSON.stringify(D.REC_PILL)});Hud.pill(${JSON.stringify(D.REC_PILL_SAVING)})` },
  'rec-pill-discard': { readme: false, page: 'rec.hud', query: '?view=pill', w: 520, h: 100, run: `Hud.pill(${JSON.stringify(D.REC_PILL)});document.querySelector('#discard').click()`, after: "Hud.tip('#discard')" },
  'rec-pill-paused-discard': { readme: false, page: 'rec.hud', query: '?view=pill', w: 520, h: 100, run: `Hud.pill(${JSON.stringify(D.REC_PILL_PAUSED)});document.querySelector('#discard').click()` },
  'rec-pill-late': { readme: false, page: 'rec.hud', query: '?view=pill', w: 520, h: 100, run: `Hud.pill(${JSON.stringify(D.REC_PILL_LATE)})` },
  'rec-fail': { readme: false, page: 'rec.hud', query: '?view=fail', w: 500, h: 176, run: `Hud.fail(${JSON.stringify(D.REC_FAIL)})` },
  'rec-card-parts': { readme: false, page: 'rec.hud', query: '?view=card', w: 580, h: 200,
    run: `Hud.card(${JSON.stringify(Object.assign({}, D.REC_CARD, { name: lang === 'en' ? 'Screen Recording 2026-12-11 14.02.11 (Part 1).mov' : 'Ekran Kaydı 2026-12-11 14.02.11 (Bölüm 1).mov', life: 20, warn: { title: 'Bölümler Ayrı Kaydedildi', text: 'Birleştirilemedi, 3 bölüm · ayrıntı: last.log' } }))})` },
  'rec-card': { readme: false, page: 'rec.hud', query: '?view=card', w: 580, h: 200, desktop: true,
    run: `Hud.card(${JSON.stringify(D.REC_CARD)});(()=>{const i=new Image();i.onload=()=>{const c=document.createElement('canvas');c.width=360;c.height=246;c.getContext('2d').drawImage(i,245,108,950,648,0,0,360,246);Hud.update({poster:c.toDataURL('image/jpeg',.85),dur:42.5,w:1900,h:1296,size:18.4e6})};i.src=__desk})()` },
  // the editor with the circle mask (a circle recording opens like this)
  'rec-circle': { readme: false, page: 'rec', w: 1212, h: 792, desktop: true, run: `(${D.REC_DEMO})(__desk).then(o=>Rec.load(Object.assign(o,{mask:'circle'})))`, wait: 'window.__recReady === true',
    after: "Rec.seek(2.5)" },
  // Pastia Videolar: the grid with the detail rail, a card being scrubbed, the empty state, the player
  'clipboard-videos': { readme: false, page: 'clipboard', w: 1060, h: 660, desktop: true,
    run: `window.__clip=${JSON.stringify(D.CLIP)};(${D.VIDEO_DEMO})(__desk,${JSON.stringify(D.VIDEOS)},false)`,
    after: "(()=>{const p=document.querySelectorAll('.vpo')[1].getBoundingClientRect();const x=p.left+p.width*.62,y=p.top+p.height/2;document.elementFromPoint(x,y).dispatchEvent(new MouseEvent('mousemove',{clientX:x,clientY:y,bubbles:true}))})()" },
  // Pastia İndir: a copied video link with its quality sheet, and the download dock with three jobs.
  'clipboard-download': { readme: false, page: 'clipboard', w: 1060, h: 660, desktop: true,
    run: `(()=>{const now=Date.now()/1000,c=${JSON.stringify(D.CLIP)};c.items=[{id:'yt',kind:'text',text:'https://www.youtube.com/watch?v=dQw4w9WgXcQ',len:43,words:1,lines:1,t:now-40,app:'Safari'}].concat(c.items);
      c.downloads={ready:true,ffmpeg:true,jobs:[
        {id:'a',state:'running',title:'Swift Concurrency in Practice: async let, TaskGroup and actors',thumb:__desk,percent:62.4,speed:8.4e6,eta:41,total:612e6},
        {id:'b',state:'running',title:'Lo-fi beats to code to',audio:true,percent:null,post:true},
        {id:'c',state:'failed',title:'Members-only stream',error:'Join this channel to get access to members-only content on level: Patron',hint:'cookies',browser:'safari'},
        {id:'d',state:'done',title:'Istanbul in 4K – Bosphorus at sunrise',thumb:__desk,files:1,name:'Istanbul in 4K [x1].mp4'}]};
      Clip.open(c);Clip.dlOpen({id:'yt'});
      Clip.dlInfo({id:'yt',title:'Designing Calm Interfaces — a talk about motion, restraint and type',uploader:'Config',site:'YouTube',duration:1834,thumb:__desk,ffmpeg:true,subs:['tr','en'],inList:false,
        heights:[{height:2160,size:2.1e9,h264:false},{height:1440,size:1.1e9,h264:false},{height:1080,size:612e6,h264:true},{height:720,size:301e6,h264:true},{height:480,size:140e6,h264:true}],audioSize:29e6});
      document.querySelector('[data-dl="q"][data-q="1080"]').dispatchEvent(new MouseEvent('mousedown',{bubbles:true}));
      document.querySelector('[data-dl="tog"][data-k="trim"]').dispatchEvent(new MouseEvent('mousedown',{bubbles:true}));})()` },
  // the İndir tab: the page with three downloads running and two finished
  'clipboard-download-page': { readme: false, page: 'clipboard', w: 1060, h: 660, desktop: true,
    run: `(()=>{const now=Date.now()/1000,c=${JSON.stringify(D.CLIP)};c.items=[{id:'yt',kind:'text',text:'https://www.youtube.com/watch?v=dQw4w9WgXcQ',len:43,words:1,lines:1,t:now-40,app:'Safari'}].concat(c.items);
      c.downloads={ready:true,ffmpeg:true,jobs:[
        {id:'a',state:'running',title:'Swift Concurrency in Practice: async let, TaskGroup and actors',thumb:__desk,percent:62.4,speed:8.4e6,eta:41,total:612e6},
        {id:'b',state:'running',title:'Lo-fi beats to code to',audio:true,percent:null,post:true},
        {id:'p',state:'running',title:'Rust for Swift developers',thumb:__desk,percent:18,index:3,count:12,speed:5.1e6,eta:190,total:240e6},
        {id:'c',state:'failed',title:'Members-only stream',error:'Join this channel to get access to members-only content on level: Patron',hint:'cookies',browser:'safari'},
        {id:'d',state:'done',title:'Istanbul in 4K – Bosphorus at sunrise',thumb:__desk,files:1,name:'Istanbul in 4K [x1].mp4'}]};
      Clip.open(c);Clip.openDownloads();})()` },
  // the İndir tab on a first visit: suggestions from the clipboard, no downloads yet
  'clipboard-download-empty': { readme: false, page: 'clipboard', w: 1060, h: 660,
    run: `(()=>{const now=Date.now()/1000,c=${JSON.stringify(D.CLIP)};c.items=[{id:'yt',kind:'text',text:'https://www.youtube.com/watch?v=dQw4w9WgXcQ',len:43,words:1,lines:1,t:now-40,app:'Safari'},{id:'ig',kind:'text',text:'https://www.instagram.com/reel/C9xYz/',len:37,words:1,lines:1,t:now-400,app:'Chrome'}].concat(c.items);
      c.downloads={ready:true,ffmpeg:true,jobs:[],key:'⌃⌥D'};Clip.open(c);Clip.openDownloads();})()` },
  // the quality sheet on the İndir tab (⌃⌥D from a browser), one download already running
  'clipboard-download-tab': { readme: false, page: 'clipboard', w: 1060, h: 660, desktop: true,
    run: `(()=>{const now=Date.now()/1000,c=${JSON.stringify(D.CLIP)};c.items=[{id:'yt',kind:'text',text:'https://www.youtube.com/watch?v=dQw4w9WgXcQ',len:43,words:1,lines:1,t:now-40,app:'Safari'}].concat(c.items);
      c.downloads={ready:true,ffmpeg:true,jobs:[{id:'a',state:'running',title:'Swift Concurrency in Practice: async let, TaskGroup and actors',thumb:__desk,percent:62.4,speed:8.4e6,eta:41,total:612e6}]};
      Clip.open(c);Clip.dlOpen({id:'yt',tab:true});
      Clip.dlInfo({id:'yt',title:'Designing Calm Interfaces — a talk about motion, restraint and type',uploader:'Config',site:'YouTube',duration:1834,thumb:__desk,ffmpeg:true,subs:['tr','en'],inList:false,
        heights:[{height:2160,size:2.1e9,h264:false},{height:1440,size:1.1e9,h264:false},{height:1080,size:612e6,h264:true},{height:720,size:301e6,h264:true},{height:480,size:140e6,h264:true}],audioSize:29e6});})()` },
  // the same sheet with nothing downloading: two columns, a part picked on the track; then the waiting and failing states
  'clipboard-download-sheet': { page: 'clipboard', w: 1060, h: 660, desktop: true,
    run: `(()=>{const c=${JSON.stringify(D.CLIP)};c.downloads={ready:true,ffmpeg:true,jobs:[]};Clip.open(c);Clip.openDownloads();dlInput().value='https://www.youtube.com/watch?v=dQw4w9WgXcQ';openSheet('yt');
      Clip.dlInfo({id:'yt',title:${JSON.stringify(lang === 'en' ? 'Istanbul in 4K: Sunset on the Bosphorus' : 'İstanbul 4K: Boğaz’da Gün Batımı')},uploader:${JSON.stringify(lang === 'en' ? 'Demo Channel' : 'Demo Kanalı')},site:'YouTube',duration:1834,thumb:'assets/saver/istanbul-preview.jpg',ffmpeg:true,subs:['tr','en'],inList:true,
        heights:[{height:2160,size:2.1e9,h264:false},{height:1440,size:1.1e9,h264:false},{height:1080,size:612e6,h264:true},{height:720,size:301e6,h264:true},{height:480,size:140e6,h264:true}],audioSize:29e6});
      Object.assign(dl.sheet.pick,{q:'1080',trim:true,from:'4:10',to:'18:30'});sheetSync();})()` },
  'clipboard-download-loading': { readme: false, page: 'clipboard', w: 1060, h: 660,
    run: `(()=>{const c=${JSON.stringify(D.CLIP)};c.downloads={ready:true,ffmpeg:true,jobs:[]};Clip.open(c);Clip.openDownloads();dlInput().value='https://youtu.be/dQw4w9WgXcQ';openSheet('yt');})()` },
  'clipboard-download-error': { readme: false, page: 'clipboard', w: 1060, h: 660,
    run: `(()=>{const c=${JSON.stringify(D.CLIP)};c.downloads={ready:true,ffmpeg:true,jobs:[]};Clip.open(c);Clip.openDownloads();dlInput().value='https://example.com/page';openSheet('yt');Clip.dlInfo({id:'yt',error:'Unsupported URL: https://example.com/page'});})()` },
  'clipboard-download-setup': { readme: false, page: 'clipboard', w: 1060, h: 660,
    run: `(()=>{const c=${JSON.stringify(D.CLIP)};c.downloads={ready:false,ffmpeg:false,jobs:[]};Clip.open(c);Clip.openDownloads();})()` },
  // the states a demo never shows: nothing yet, one short item, long names, no match, a hub with little or too much in it
  ...HARD,
  'clipboard-videos-empty': { readme: false, page: 'clipboard', w: 1060, h: 660,
    run: `Clip.setItems(Object.assign(${JSON.stringify(D.CLIP)},{videos:[],recDir:'~/Movies/Nimbstia'}));Clip.open();Clip.openVideos();` },
  'clipboard-videos-lightbox': { readme: false, page: 'clipboard', w: 1060, h: 660, desktop: true,
    run: `window.__clip=${JSON.stringify(D.CLIP)};(${D.VIDEO_DEMO})(__desk,${JSON.stringify(D.VIDEOS)},true).then(()=>(${D.REC_DEMO})(__desk)).then(o=>{window.__vsrc=o.src;document.querySelector('.vcard.sel .vplay').dispatchEvent(new MouseEvent('mousedown',{bubbles:true}));Clip.vplay({id:${JSON.stringify(D.VIDEOS[0].id)},src:o.src});window.__recReady=true})`,
    wait: 'window.__recReady === true', after: "(()=>{const v=document.querySelector('#vlb video');if(v){v.pause();v.currentTime=4.2}})()" },
};

// README pictures are WebP (a ninth of the PNG, still with its transparent corners); Chromium encodes them itself.
async function saveWebp(b, png, file) {
  const pg = await b.newPage();
  const url = await pg.evaluate(async src => {
    const im = new Image(); im.src = src; await im.decode();
    const c = document.createElement('canvas'); c.width = im.naturalWidth; c.height = im.naturalHeight;
    c.getContext('2d').drawImage(im, 0, 0);
    return c.toDataURL('image/webp', 0.9);
  }, 'data:image/png;base64,' + png.toString('base64'));
  await pg.close();
  fs.writeFileSync(file, Buffer.from(url.split(',')[1], 'base64'));
}

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch();
  const desks = {}, jobs = [];
  for (const [name, P] of Object.entries(PANELS)) {
    if (only.length && !only.includes(name)) continue;
    const detail = P.page === 'pulstia';
    if (readme && (P.readme === false || (detail && !['pulstia-awake','pulstia-saver','pulstia-solo','pulstia-art'].includes(name)))) continue;
    if (readme && !turkish && ['pulstia-solo','pulstia-art'].includes(name)) continue;
    const density = turkish && (detail || ['clipboard','clipboard-download-sheet','projects','layouts'].includes(name)) ? 2 : scale;
    // the demo movies (demo.js) crop a 1440-pixel desktop, so only Clipstia gets a sharper one
    const at = (P.page || name) === 'shot' ? scale : 1;
    if (P.desktop && !desks[at]) {
      const pg = await b.newPage({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: at });
      await pg.goto('file://' + path.join(__dirname, 'desktop.html') + '?lang=' + lang);
      await pg.waitForTimeout(400);
      desks[at] = 'data:image/png;base64,' + (await pg.screenshot()).toString('base64');
      await pg.close();
    }
    for (const theme of ['light', 'dark']) jobs.push(Object.assign(async () => {
      const pg = await b.newPage({ viewport: { width: P.w, height: P.h }, deviceScaleFactor: density, colorScheme: theme });
      const errs = [];
      pg.on('pageerror', e => errs.push(e.message));
      await pg.addInitScript(([d, lang]) => {
        window.__msgs = []; window.__desk = d; window.NB_LANG = lang;
        const h = { postMessage: m => window.__msgs.push(m) };
        window.webkit = { messageHandlers: new Proxy({}, { get: () => h }) };
      }, [P.desktop ? desks[at] : null, lang]);
      await pg.goto('file://' + path.join(ROOT, (P.page || name) + '.html') + (P.query || ''));
      await pg.evaluate(t => { document.documentElement.dataset.theme = t; }, theme);
      // Show daytime and evening in the documentation, irrespective of the build machine's clock.
      if (name === 'pulstia-art' || name === 'pulstia-saver' || name === 'pulstia-awake') {
        await pg.clock.setFixedTime(new Date(2026, 11, 12, theme === 'light' ? 10 : 21, 30));
        await pg.evaluate(P.run);
      } else if (name === 'pulstia' || name === 'pulstia-solo') {
        const date = new Date(2026, 11, 12, theme === 'light' ? 10 : name === 'pulstia-solo' ? 1 : 22, 24);
        await pg.clock.setFixedTime(date);
        const hub = { ...D.POP, now: date.getTime()/1000, awakeSince: date.getTime()/1000 - 5100, vpn: {...D.POP.vpn, since: date.getTime()/1000 - 4520} };
        await pg.evaluate(d => Pulse.open(d), name === 'pulstia-solo' ? D.SOLO : hub);
      } else await pg.evaluate(P.run);
      if (P.wait) { await pg.waitForFunction(P.wait, null, { timeout: 60000 }); await pg.waitForTimeout(900); }
      if (P.after) await pg.evaluate(P.after);
      await pg.waitForTimeout(1100);
      if (P.fit) {
        const h = await pg.evaluate(() => Math.ceil(document.getElementById('app').getBoundingClientRect().bottom + 10));
        await pg.setViewportSize({ width: P.w, height: h });
        await pg.waitForTimeout(100);
      }
      const dir = turkish && detail ? path.dirname(out) : out;
      const basename = readme && !turkish ? (detail ? 'en-'+name : P.file || name) : name;
      const shot = await pg.screenshot({ omitBackground: true, clip: P.clip });
      if (readme) await saveWebp(b, shot, path.join(dir, `${basename}-${theme}.webp`));
      else fs.writeFileSync(path.join(dir, `${basename}-${theme}.png`), shot);
      if (errs.length) process.exitCode = 1;
      if (errs.length) console.log(`${name} (${theme}):\n  ` + errs.join('\n  '));
      await pg.close();
    }, { slow: !!P.wait }));
  }
  // four pages at a time; the ones that play a movie need the machine to themselves and come last, one by one
  const queue = jobs.filter(j => !j.slow), worker = async () => { while (queue.length) await queue.shift()(); };
  await Promise.all([worker(), worker(), worker(), worker()]);
  for (const j of jobs) if (j.slow) await j();
  if (readme) { // compose the README hero from the fresh screenshots
    for (const theme of ['light', 'dark']) {
      const pg = await b.newPage({ viewport: { width: 1600, height: 980 }, deviceScaleFactor: 1 });
      await pg.goto('file://' + path.join(ROOT, 'assets/hero.html') + '?theme=' + theme + '&lang=' + lang);
      await pg.waitForFunction(() => document.title === 'ready');
      await saveWebp(b, await pg.screenshot({ omitBackground: true }), path.join(ROOT, `assets/hero-${turkish ? 'tr-' : ''}${theme}.webp`));
      await pg.close();
    }
  }
  await b.close();
})();
