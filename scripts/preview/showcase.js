// Build an offline, self-contained demo of the real hub. Never attach a native bridge.
const fs = require('node:fs');
const path = require('node:path');
const {POP,SOLO,BATT,HUB_WIDTH} = require('./demo');
const read = file => fs.readFileSync(path.join(__dirname, '../..', file));
const inline = (file, mime) => 'data:' + mime + ';base64,' + read(file).toString('base64');
const theme = read('theme.css').toString().replace(/assets\/fonts\/[\w.-]+\.woff2/g, f => inline(f,'font/woff2'));
const gallery = {}, originals = [];
for (const file of fs.readdirSync(path.join(__dirname,'../../assets/saver'))) {
  if (file.endsWith('-5k.jpg')) {
    const url = inline('assets/saver/'+file,'image/jpeg');
    originals.push(`<script type="text/plain" id="full-${file.split('-')[0]}">${url}</script>`);
  }
  if (file.endsWith('-preview.jpg')) gallery[file.split('-')[0]]=inline('assets/saver/'+file,'image/jpeg');
}
const out = path.join(__dirname,'out','Nimbstia.html');

function preview(demo) {
  const pick = document.getElementById('preset');
  const notice = document.getElementById('notice');
  const overlay = document.getElementById('simulated');
  const galleryStyle = id => {
    const full = document.getElementById('full-'+id);
    if (full) return `url("${full.textContent}")`;
    return window.NB_GALLERY[id] ? 'var(--scene-'+id+')' : '';
  };
  let prefs = {style:'istanbul',idle:0}, model, timeout;
  function size() {
    const z = Math.min(1,innerWidth/demo.width);
    document.body.style.zoom=z;
    document.body.style.width=demo.width+'px';
    document.documentElement.style.setProperty('--preview-h',Math.round(innerHeight/z-82)+'px');
  }
  size();
  window.addEventListener('resize',size);
  function flash(text) {
    notice.textContent=text;
    notice.hidden=false;
    clearTimeout(timeout);
    timeout=setTimeout(()=>notice.hidden=true,1700);
  }
  function reset(){
    Pulse.close();
    model = JSON.parse(JSON.stringify(pick.value === 'work' ? demo.work : demo.solo));
    model.theme = document.documentElement.dataset.theme || 'dark';
    model.power = {...prefs};
    model.now = Math.floor(Date.now()/1000);
    if (model.toggles.awake) model.awakeSince = model.now-5100;
    if (model.vpn) model.vpn.since = model.now-4520;
    Pulse.open(model);
  }
  function dismiss() { overlay.hidden=true; overlay.style.removeProperty('background-image'); }
  overlay.onclick=dismiss;
  // Mirror the desktop saver in the interactive tour. Ignore the pointer that opened it.
  let ignoreUntil, lastMove, travel;
  overlay.onmousemove = e => {
    const now = performance.now();
    if (now < ignoreUntil) return;
    const elapsed = now - lastMove;
    const distance = Math.hypot(e.movementX,e.movementY);
    travel = (elapsed > 450 ? 0 : Math.max(0,travel - elapsed * .12)) + Math.min(distance,170);
    lastMove = now;
    if (travel >= 280) dismiss();
  };
  document.addEventListener('keydown',e=>{
    if(!overlay.hidden){e.preventDefault();e.stopImmediatePropagation();dismiss()}
  },true);
  pick.onchange=reset;
  document.getElementById('replay').onclick=reset;
  window.simulate = m => {
    if(m.action==='size'||m.action==='ready')return;
    if(m.action==='reload'||m.action==='close')return reset();
    if(m.action==='toggleTheme')model.theme=model.theme==='light'?'dark':'light';
    else if(m.action==='toggle' && m.id==='saver'){
      overlay.className='scene '+prefs.style;
      overlay.classList.toggle('clockless',prefs.clock===false);
      // Multi-megabyte data URLs exceed the custom property limit in Chromium.
      overlay.style.backgroundImage=galleryStyle(prefs.style);
      overlay.querySelector('time').textContent=new Date().toTimeString().slice(0,5);
      overlay.querySelector('small').textContent=new Date().toLocaleDateString('tr-TR',{weekday:'long',day:'numeric',month:'long'});
      ignoreUntil = lastMove = performance.now() + 1000;
      travel = 0;
      overlay.hidden=false;
      return;
    }else if(m.action==='toggle'&&['awake','mic'].includes(m.id)){
      model.toggles[m.id]=!model.toggles[m.id];
      if(m.id==='awake'){model.awakeSince=Date.now()/1000;model.power.awakeUntil=null}
    }else if(m.action==='awakeFor'){
      model.toggles.awake=true;
      model.awakeSince=Date.now()/1000;
      model.power.awakeUntil=m.minutes ? model.awakeSince+m.minutes*60 : null;
    }else if(m.action==='saverStyle')prefs.style=model.power.style=m.style;
    else if(m.action==='saverClock')prefs.clock=model.power.clock=m.enabled;
    else if(m.action==='saverHub')prefs.matchHub=model.power.matchHub=m.enabled;
    else if(m.action==='saverIdle')prefs.idle=model.power.idle=Math.max(m.minutes,0);
    else if(m.action==='battery')return Pulse.setBattery({...demo.battery,...model.system.battery});
    else if(m.action==='procs'){
      const list=['Google Chrome','Visual Studio Code','WindowServer','Hammerspoon','Finder'].map((name,i)=>({name,cpu:[16.7,7,4,1.1,.5][i],mb:[4055,1453,622,162,85][i]}));
      return Pulse.setProcs({list,cores:10,cpuLoad:model.system.cpu,memPct:model.system.mem,memMB:16384,usedMB:Math.round(model.system.mem*16384/100)});
    }else if(m.action==='fold')model.portsFolded=m.v;
    else if(m.action==='port'&&m.v==='stop')model.ports=model.ports.filter(p=>p.port!==m.port);
    else if(m.action==='keyCancel')return;
    else {
      if(m.action==='keyCapture')Pulse.keyResult({id:m.id,done:true});
      const tool=m.action==='tool'&&model.tools.find(t=>t.id===m.id);
      return flash((tool ? tool.name+' · ' : '')+'Önizlemede sistem işlemi yapılmaz.');
    }
    model.now=Date.now()/1000;
    Pulse.set(model);
  };
  reset();
}

const style = `
html{min-height:100%;background:radial-gradient(ellipse at 27% 9%,#2a3556,transparent 62%),radial-gradient(ellipse at 94% 87%,#452f4c,transparent 57%),#0a1020}
body{margin:auto;background:none}
#app{max-height:var(--preview-h)}
#demo-nav{display:flex;align-items:center;gap:12px;color:#dbe3f6;height:50px;padding-inline:8px}
#demo-nav b{margin-right:auto;font-weight:560;font-size:13px}
#demo-nav button,#demo-nav select{cursor:pointer;background:#ffffff11;color:inherit;border:none;border-radius:10px;padding:8px 10px;font:inherit}
#notice{position:fixed;bottom:80px;left:50%;transform:translateX(-50%);background:#121827;color:white;border-radius:16px;padding:12px 20px;white-space:nowrap;z-index:12}
#simulated{position:fixed;inset:0;color:white;z-index:15;background:#060c1b center/cover;text-align:center;padding-top:12vh;isolation:isolate}
#simulated time{display:block;font-size:min(16vw,18vh);font-weight:600;line-height:1.1}
#simulated small{font-size:clamp(16px,2.4vh,40px)}
#simulated.clockless :is(time,small){display:none}
#simulated .hint{position:absolute;bottom:4%;left:0;right:0;opacity:.84}
#simulated:not([hidden]){animation:nb-rise .45s var(--ease-out) both}
`;
const page = read('pulstia.html').toString()
  .replace('<head>', '<head><meta http-equiv="Content-Security-Policy" content="default-src \'none\'; script-src \'unsafe-inline\'; style-src \'unsafe-inline\'; img-src data:; font-src data:">')
  .replace('<link rel="stylesheet" href="theme.css">',()=>'<style>'+theme+'</style>')
  .replace(/<script src="(motion|i18n)\.js"><\/script>/g,(_,name)=>'<script>'+read(name+'.js')+'</script>')
  .replace('</head>',()=>'<style>'+style+'</style></head>')
  .replace(/assets\/ui\/[a-z]+\.(jpg|svg|png)/g,(file,ext)=>inline(file, {jpg:'image/jpeg',svg:'image/svg+xml',png:'image/png'}[ext]))
  .replace('</head>',()=>'<script>window.NB_GALLERY='+JSON.stringify(gallery)+'</script></head>')
  .replace('<body>',`<body><nav id="demo-nav"><b>Nimbstia · Önizleme</b><select id="preset" aria-label="Senaryo"><option value="solo">Kişisel</option><option value="work">Geliştirici</option></select><button id="replay">Tekrar Oynat</button></nav>`)
  .replace(/const post = m => .+/, 'const post = m => window.simulate?.(m);')
  .replace('</body>',()=>`<div id="notice" role="status" hidden></div><div id="simulated" hidden><small></small><time></time><div class="hint">Önizleme · Çıkmak için fareyi hareket ettir veya tıkla</div></div>
    ${originals.join("")}\n    <script>(${preview})(${JSON.stringify({width:HUB_WIDTH,work:POP,solo:SOLO,battery:BATT}).replace(/</g,'\\u003c')})</script></body>`);
if (page.includes('window.webkit.messageHandlers')) throw Error('Native bridge still present');
fs.mkdirSync(path.dirname(out),{recursive:true});
fs.writeFileSync(out,page);
console.log(out);
