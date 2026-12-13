// Regenerate the legacy fallback used when the native saver cannot open an image. All randomness is seeded.
// The top centre stays clear for the clock. The app loads a still image, never a browser.
const {chromium} = require('playwright');
const path = require('node:path');

function draw() {
  const c = document.createElement('canvas');
  document.body.append(c);
  c.width = 3200; c.height = 1800;
  const g = c.getContext('2d');
  g.scale(2,2);
  let seed = 34567;
  const rand = () => ((seed = Math.imul(1664525,seed) + 1013904223 >>> 0) / 4294967296);
  const rect = (x,y,w,h,col) => {g.fillStyle=col;g.fillRect(x,y,w,h)};
  const disk = (x,y,r,col) => {g.fillStyle=col;g.beginPath();g.arc(x,y,r,0,Math.PI*2);g.fill()};
  function grad(y,z,stops) {
    const p=g.createLinearGradient(0,y,0,z);
    for(const [t,color] of stops) p.addColorStop(t,color);
    return p;
  }
  function glow(x,y,r,col) {
    const p=g.createRadialGradient(x,y,0,x,y,r);
    p.addColorStop(0,col); p.addColorStop(1,col.slice(0,7)+'00');
    disk(x,y,r,p);
  }
  function path(d,color,width=0) {
    const p=new Path2D(d);
    if (!width) { g.fillStyle=color;g.fill(p); }
    else {g.strokeStyle=color;g.lineWidth=width;g.stroke(p)}
  }
  const sky=grad(0,649,[[0,'#071332'],[.34,'#253c7b'],[.62,'#725aab'],[.84,'#e4859a'],[.95,'#ffb178'],[1,'#ffdc9e']]);
  rect(0,0,1600,650,sky);
  glow(1170,580,510,'#ff965f73');
  glow(200,480,440,'#387df774');
  for(let i=0;i<430;i++){
    const x=rand()*1600,y=rand()*440;
    if(Math.abs(x-800)<300 && y<310 && rand()>.1)continue;
    const bright=rand()**5;
    g.globalAlpha=(.2+.77*rand())*(1-y/520);
    disk(x,y,.45+bright*1.1,'#effcff');
    if(bright>.94){glow(x,y,10,'#c0daff8e');rect(x-.36,y-4,.72,8,'white');rect(x-3,y-.36,6,.72,'white')}
  }
  g.globalAlpha=1;
  const mx=1210,my=318;
  glow(mx,my,161,'#ffdeaf99');glow(mx,my,76,'#fff3bfaa');disk(mx,my,36,'#fff9d8');
  for(let i=0;i<17;i++){
    const x=rand()*1690-90,y=340+rand()*180,w=rand()*320+60;
    g.globalAlpha=.06+.12*rand();
    path('M'+x+' '+y+'q'+w*.26+' -9 '+w*.41+' -6q'+w*.22+' -19 '+w*.59+' 0Z','#ffe1da');
  }
  g.globalAlpha=1;
  const waterY=653;
  rect(0,waterY,1600,250,grad(653,900,[[0,'#ac82ac'],[.19,'#5b589e'],[.54,'#273e7d'],[1,'#0a214c']]));
  const shore = (n,x) => 512+n*32+Math.sin(x/141+n)*22+Math.cos(x/81+n)*9+Math.sin(x/29)*3+64*Math.sin(x/1600*Math.PI);
  for(let n=0;n<4;n++){
    const col=['#86649b','#655593','#3d457e','#252f61'][n];
    for(let x=0;x<1600;x++){
      const y=shore(n,x)-rand()*4;
      if(y<waterY)rect(x,y,1,waterY-y,col);
    }
    for(let i=0;i<370;i++){
      const x=rand()*1600,y=shore(n,x),w=4+rand()*18,h=4+rand()*18;
      if(y>=waterY)continue;
      rect(x,y-h,w,Math.min(h+9,waterY-y+h),col);
      for(let j=0;j<4;j++)if(rand()<.45)rect(x+rand()*w,y-h+rand()*h,1+rand(),1,'#ffdc9399');
    }
  }
  const ink='#16254e', gold='#ffbf78';
  function minaret(x,y,h) {
    rect(x-2,y-h,4,h,ink);
    for(let i=1;i<4;i++)rect(x-4,y-h+i*10,8,2,ink);
    path('M'+(x-3)+' '+(y-h)+'l3 -21 3 21Z',ink);
    disk(x,y-h-21,1,gold);
  }
  for(const x of [228,244,337,353])minaret(x,620,x===228||x===353?79:91);
  for(const [x,y,r] of [[290,589,28],[260,602,20],[320,602,20]]){
    disk(x,y,r,ink);rect(x-r,y,r*2,32,ink);
    rect(x-.8,y-r-7,1.6,8,ink);disk(x,y-r-7,1.5,gold);
  }
  for(let i=0;i<700;i++){
    const x=rand()*1600,y=612+27*Math.sin(x/1600*Math.PI)+Math.sin(x/71)*9-rand()*12;
    const w=4+rand()*20;
    rect(x,y,w,waterY-y,ink);
    for(let j=0;j<13;j++){
      const a=x+rand()*w,b=y+rand()*(waterY-y);
      if(rand()>.6)rect(a,b,1.8,1,rand()<.5?'#ffb176':'#ffd8a8');
    }
  }
  for(let i=0;i<210;i++){
    const x=rand()*1600,y=waterY-3-rand()*5;
    glow(x,y,6,'#ffa65b68');disk(x,y,1.3,'#ffdc88');
    for(let j=0;j<15;j++)rect(x+rand()*10,654+rand()**3*66,1+rand()*6,.45+rand(), '#ffd48a47');
  }
  for(let i=0;i<1800;i++){
    const x=rand()*1600,y=654+rand()*250;
    rect(x,y,rand()*(y-600)*.16+2,rand()*1.5,rand()<.56?'#c5e0ff11':'#040e2b23');
  }
  for(let i=0;i<235;i++){
    const y=rand()*210,w=9+y*.5;
    rect(mx+(rand()-.65)*w*1.7,655+y,4+rand()*w,.5+rand()*1.5,'#ffd08339');
  }
  // Two offset sets of suspension cables, tapering into the far shore.
  function cable(x1,y1,x2,y2,sag,offset) {
    for(let x=x1;x<=x2;x++){
      const t=(x-x1)/(x2-x1),y=y1+(y2-y1)*t+4*sag*t*(1-t);
      rect(x+offset,y,1.5,3,ink);
      if(x%16===0)rect(x+offset,y,1,575-x*.013-y,ink);
      if(x%9===0 && !offset)disk(x,y+1,1.15,'#ffd69d');
    }
  }
  for(const offset of [-13,0]){
    cable(29,574,518,405,72,offset);
    cable(518,405,1058,359,147,offset);
    cable(1058,359,1580,551,93,offset);
  }
  path('M0 574 1600 552 1600 565 0 582Z',ink);
  for(let x=0;x<1600;x+=7)rect(x,576-x*.0137,3.5,1.7,rand()>.16?'#ffe7a1':'#ef7052');
  for(const [x,y] of [[518,394],[1058,348]]){
    for(const j of [-19,0]){
      rect(x+j,y,10,663-y,ink);rect(x+j+1,y+6,1.6,652-y,'#4b497d');
      disk(x+j+5,y,2.2,'#ff845e');glow(x+j+5,y,9,'#ff76518a');
    }
    for(const k of [y+14,y+60,603,635])rect(x-18,k,24,5,ink);
    rect(x-30,655,50,12,ink);
    for(let j=0;j<88;j++)rect(x-34+rand()*38,667+rand()*81,rand()*28,rand()*2,'#0a1d492e');
  }
  // A small Istanbul ferry with lit decks and broken reflections.
  g.translate(741,753);
  path('M-99 0H99L75 20H-76Z','#081936');
  for(let k=0;k<3;k++){
    const w=75-k*13;
    rect(-w,-(k+1)*10,w*2,10,'#ffe4b0');rect(-w-2,-(k+1)*10,w*2+4,3,ink);
    for(let x=-w+4;x<w-3;x+=8)rect(x,-k*10-6,5,4,ink);
  }
  rect(-28,-45,13,15,ink);rect(-28,-41,13,3,'#e77752');
  rect(38,-55,1.5,28,ink);disk(39,-55,2,'#fff7cc');
  for(let i=0;i<220;i++)rect(rand()*178-85,22+rand()**2*47,rand()*12+3,rand()*1.7,rand()>.85?'#ffc47757':'#0719393a');
  for(let i=0;i<180;i++)rect(-260+rand()*183,15+rand()*12,rand()*34,1,'#b7d3fe42');
  g.resetTransform();
  const pixels=g.getImageData(0,0,c.width,c.height);
  for(let i=0;i<pixels.data.length;i+=4){
    const d=(rand()-.5)*6;
    for(let k=0;k<3;k++)pixels.data[i+k]+=d;
  }
  g.putImageData(pixels,0,0);
  const thumb=document.createElement('canvas'); thumb.width=960; thumb.height=540;
  const ctx=thumb.getContext('2d'); ctx.imageSmoothingQuality='high';ctx.drawImage(c,0,0,960,540);
  return [c.toDataURL('image/jpeg',.94),thumb.toDataURL('image/jpeg',.89)];
}

(async()=>{
  const b=await chromium.launch();
  try {
    const p=await b.newPage();
    const images=await p.evaluate(draw);
    for(const [i,file] of ['istanbul.jpg','istanbul-preview.jpg'].entries()){
      require('node:fs').writeFileSync(path.join(__dirname,'../../assets',file),Buffer.from(images[i].split(',')[1],'base64'));
    }
  }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
