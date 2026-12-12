// Median JS + synchronous layout time, excluding native I/O, paint and first page load.
// Use the same machine, browser build and fixture sizes when comparing revisions.
const { chromium } = require('playwright');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');
const demo = require('./demo');

(async () => {
  const browser = await chromium.launch();
  try {
    for (const [file, api, width, height, data, count] of [
      ['clipboard','Clip',1060,660,demo.CLIP,300],
      ['projects','Projects',1180,700,demo.PROJECTS,160],
    ]) {
      const page = await browser.newPage({viewport:{width,height},reducedMotion:'reduce'});
      await page.addInitScript(() => {
        window.webkit = { messageHandlers:new Proxy({}, {get:() => ({postMessage() {}})}) };
      });
      await page.goto(pathToFileURL(resolve(__dirname, '../../' + file + '.html')).href);
      const items = Array.from({length:count}, (_,i) => {
        const source = data.items[i % data.items.length];
        return api === 'Clip'
          ? {...source,id:'item'+i,text:source.text+' demo '+i}
          : {...source,name:source.name+'-demo-'+i,path:source.path+'-demo-'+i};
      });
      const result = await page.evaluate(({api,fixture}) => {
        const tool = window[api], input = document.querySelector('#q'), list = document.querySelector('#list');
        const median = samples => samples.sort((a,b)=>a-b)[Math.floor(samples.length/2)];
        function measure(fn) {
          const start = performance.now();
          fn();
          void list.scrollHeight;
          return performance.now()-start;
        }
        const open=[], search=[], step=[];
        for (let i=0;i<11;i++) {
          const copy = structuredClone(fixture);
          const enter = measure(() => {
            if (tool.open.length) tool.open(copy);
            else { tool.setItems(copy); tool.open(); }
          });
          if (list.querySelectorAll('.row').length !== fixture.items.length) throw Error('Unexpected row count');
          const type = measure(() => {
            input.value='demo';
            input.dispatchEvent(new Event('input'));
          });
          const down = measure(() => input.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowDown',bubbles:true})));
          if (i>=2) {open.push(enter);search.push(type);step.push(down);}
          tool.close();
        }
        return [open,search,step].map(arr=>median(arr).toFixed(1));
      }, {api,fixture:{...data,items}});
      console.log(file, count, 'rows, median ms (open, search, arrow)', result.join(' / '));
      await page.close();
    }
  } finally { await browser.close(); }
})().catch(err => { console.error(err); process.exitCode=1; });
