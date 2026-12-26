// Nimbstia motion helpers, shared by every panel (panel.lua inlines this file like i18n.js; file://
// pages load it with <script src>). The CSS half and what each motion means: theme.css, MOTION SYSTEM.
// Every helper is safe to call again while it is still running (it starts from where things are on
// screen), and with prefers-reduced-motion each one jumps straight to its end state.
(function () {
  'use strict';
  var W = window, D = document, NB = W.NB = W.NB || {};
  var mq = W.matchMedia ? W.matchMedia('(prefers-reduced-motion: reduce)') : { matches: false };
  var reduced = NB.reduced = function () { return !!mq.matches; };
  var hasLinear = !!(W.CSS && CSS.supports && CSS.supports('transition-timing-function', 'linear(0,1)'));
  var SPRING = hasLinear
    ? 'linear(0,.075,.24,.429,.605,.751,.861,.937,.985,1.013,1.025,1.028,1.026,1.021,1.016,1.011,1.007,1.004,1.002,1,1)'
    : 'cubic-bezier(.34,1.36,.64,1)';
  var now = function () { return W.performance ? performance.now() : Date.now(); };

  // Same-length Turkish/English search fold so highlights keep their original character offsets.
  NB.fold = function (str) {
    return String(str ?? '').toLocaleLowerCase('tr').replace(/[ıöüçşğ]/g, c =>
      ({ 'ı': 'i', 'ö': 'o', 'ü': 'u', 'ç': 'c', 'ş': 's', 'ğ': 'g' })[c]);
  };
  // Keep the insertion point in the query when operating a menu. Native buttons also
  // accept VoiceOver activation (click without mousedown) and expose pressed state.
  NB.commandBar = function (input) {
    var query = input.closest('.query'), bar = input.closest('.command-bar');
    // the field on screen: Pastia's download page swaps the search for its own
    var field = function () { return input.offsetWidth ? input : Array.from(bar.querySelectorAll('input')).find(function (i) { return i.offsetWidth; }) || input; };
    // F6 visits the toolbar without taking over Tab in the search field (filter/layout shortcut).
    bar.addEventListener('keydown', function (e) {
      if (e.isComposing || e.metaKey || e.ctrlKey || e.altKey) return;
      var button = e.target.closest('button');
      if (e.key === 'F6' || (button && e.key === 'Escape')) {
        e.preventDefault();
        e.stopPropagation();
        (button ? field() : Array.from(bar.querySelectorAll('.tb:enabled')).find(function (b) { return b.offsetWidth; })).focus();
      } else if (button && ['Tab','ArrowLeft','ArrowRight'].includes(e.key)) {
        var items = Array.from(bar.querySelectorAll('button:enabled')).filter(function (b) { return b.offsetWidth; });
        var step = e.shiftKey || e.key === 'ArrowLeft' ? -1 : 1;
        e.preventDefault();
        e.stopPropagation();
        var next = items[items.indexOf(button) + step];
        if (!next && e.key === 'Tab' && !e.shiftKey) {
          next = stops()[0];
        }
        (next || field()).focus();
      } else if (button && (e.key === 'Enter' || e.key === ' ')) {
        e.stopPropagation(); // native click, no panel-level shortcut
      }
    });
    // Tab goes on from the toolbar through the panel's other actions: single [data-preview-control] buttons and every
    // button in a [data-zone]. Esc or F6 returns to the search, where Tab still filters.
    var stops = function () {
      return Array.from(D.querySelectorAll('[data-preview-control],[data-zone] button:enabled')).filter(function (b) { return b.offsetWidth; });
    };
    bar.closest('.app').addEventListener('keydown', function (e) {
      if (!e.target.closest('[data-preview-control],[data-zone] button') || e.isComposing) return;
      if (e.key === 'Tab' || e.key === 'Escape' || e.key === 'F6') {
        e.preventDefault();
        e.stopPropagation();
        var all = stops(), i = all.indexOf(e.target.closest('button'));
        var to = e.key !== 'Tab' ? null : e.shiftKey ? all[i - 1] || bar.querySelector('#closeBtn') : all[i + 1];
        (to || field()).focus();
      }
    });
    bar.addEventListener('mousedown', function (e) {
      if (e.target !== input) { e.preventDefault(); field().focus(); }
    });
    query.querySelector('.clear-query').addEventListener('click', function () {
      input.value = '';
      input.dispatchEvent(new Event('input', { bubbles:true }));
      input.focus();
    });
  };
  // Act on press with the pointer and on Enter or Space with the keyboard (a click without a pointer, detail 0).
  // The action may redraw the button: the keyboard stays on its replacement.
  NB.onPress = function (el, fn) {
    el.addEventListener('mousedown', fn);
    el.addEventListener('click', function (e) {
      if (e.detail) return;
      var b = e.target.closest('button'), id = b && JSON.stringify(b.dataset);
      fn(e);
      if (!b || b.isConnected || D.activeElement !== D.body) return;
      var same = Array.from(el.querySelectorAll('button')).find(function (x) { return JSON.stringify(x.dataset) === id; });
      if (same) same.focus();
    });
  };
  NB.bindSegment = function (group, apply) {
    group.addEventListener('mousedown', function (e) { if (e.target.closest('button')) e.preventDefault(); });
    group.addEventListener('click', function (e) {
      var button = e.target.closest('button');
      if (button) apply(button.dataset.k || button.dataset.s);
    });
  };
  NB.markSegment = function (el, active) {
    el.classList.toggle('on', active);
    el.setAttribute('aria-pressed', String(active));
  };

  NB.preview = function (root, dir) {
    var body = root.querySelector('.pv-body');
    if (!dir || !body || !body.animate || reduced()) return;
    body.animate([{opacity:.58, transform:'translateY(' + Math.sign(dir) * 6 + 'px)'}, {opacity:1, transform:'none'}],
      {duration:190, easing:'cubic-bezier(.2,.85,.3,1)'});
  };

  // One highlight that glides to `target` inside `host` (a positioned, possibly scrolling container).
  // The host's content may be re-rendered at any time: a missing highlight is created again in place.
  // opts: { cls: extra class ('ring'), animate: false to place it without motion, pad: px outset }
  var cards = function (host) { return host.id === 'content' || host.id === 'side'; }; // Panestia's two sides
  NB.glide = function (host, target, opts) {
    opts = opts || {};
    var g = host._nbGlide;
    // A change of display or filter-bar height can reflow the grid without a selection event.
    if (!host._nbResize && W.ResizeObserver) {
      host._nbResize = new ResizeObserver(function () {
        var item = host.querySelector('[role=option].sel');
        if (!item || !host.clientWidth) return;
        NB.glide(host, item, { cls: cards(host) ? 'ring' : '', animate:false });
        if (cards(host)) item.scrollIntoView({block:'nearest'});
      });
      host._nbResize.observe(host);
    }
    if (host.id === 'list' || cards(host)) {
      var field = D.getElementById('q');
      if (field) {
        var old = D.getElementById(field.getAttribute('aria-activedescendant'));
        if (old) old.setAttribute('aria-selected', 'false');
        if (target) {
          target.id = 'item-' + target.dataset.i;
          target.setAttribute('aria-selected', 'true');
          field.setAttribute('aria-activedescendant', target.id);
        } else field.removeAttribute('aria-activedescendant');
      }
    }
    if (!target) { if (g) g.remove(); host._nbGlide = null; host.classList.remove('has-glide'); return; }
    var fresh = !g || g.parentNode !== host;
    if (fresh) {
      g = D.createElement('i'); g.className = 'nb-glide' + (opts.cls ? ' ' + opts.cls : ''); g.setAttribute('aria-hidden', 'true');
      host.insertBefore(g, host.firstChild); host._nbGlide = g; host.classList.add('has-glide');
    }
    // offsets, not client rects: rows may still be rising and the panel scaling while this runs
    var x = 0, y = 0, n = target, pad = opts.pad || 0;
    while (n && n !== host) { x += n.offsetLeft; y += n.offsetTop; n = n.offsetParent; }
    if (n !== host) { // host is not positioned: fall back to rects
      var hr = host.getBoundingClientRect(), tr = target.getBoundingClientRect();
      x = tr.left - hr.left - host.clientLeft + host.scrollLeft; y = tr.top - hr.top - host.clientTop + host.scrollTop;
    }
    x -= pad; y -= pad;
    var w = target.offsetWidth + 2 * pad, h = target.offsetHeight + 2 * pad;
    var jump = fresh || opts.animate === false || reduced();
    // a held arrow key repeats every 30-80 ms: shorten the glide so the highlight keeps up with the key
    var t = now(), fast = t - (host._nbGlideT || 0) < 110; host._nbGlideT = t;
    g.style.setProperty('--glide-dur', jump ? '0s' : fast ? '.07s' : '.18s');
    g.style.width = w + 'px'; g.style.height = h + 'px';
    g.style.borderRadius = opts.radius || getComputedStyle(target).borderRadius;
    g.style.transform = 'translate3d(' + x + 'px,' + y + 'px,0)';
    if (jump) { void g.offsetWidth; g.style.removeProperty('--glide-dur'); }
  };

  // Sliding thumb of a segmented control: the item with class "on" inside `seg`. The items must stay in
  // the DOM between calls (patch classes, do not rebuild) so the thumb can travel from where it is.
  // from: a client rect to start from when the control itself was rebuilt (optional).
  NB.thumb = function (seg, animate, from) {
    var on = seg.querySelector('.on'), t = seg._nbThumb;
    if (!on) { if (t) t.style.opacity = 0; return; }
    var fresh = !t || t.parentNode !== seg;
    if (fresh) {
      t = D.createElement('i'); t.className = 'seg-thumb'; t.setAttribute('aria-hidden', 'true');
      seg.insertBefore(t, seg.firstChild); seg._nbThumb = t; seg.classList.add('has-thumb');
    }
    var sr = seg.getBoundingClientRect(), prev = fresh && from ? from : t.getBoundingClientRect();
    (t.getAnimations ? t.getAnimations() : []).forEach(function (a) { a.cancel(); });
    var x = on.offsetLeft, y = on.offsetTop, w = on.offsetWidth, h = on.offsetHeight;
    t.style.opacity = 1; t.style.left = x + 'px'; t.style.top = y + 'px'; t.style.width = w + 'px'; t.style.height = h + 'px';
    if ((fresh && !from) || animate === false || reduced() || !prev.width || !t.animate || !w) return;
    var dx = prev.left - sr.left - seg.clientLeft + seg.scrollLeft - x, dy = prev.top - sr.top - seg.clientTop + seg.scrollTop - y;
    if (Math.abs(dx) < .5 && Math.abs(dy) < .5 && Math.abs(prev.width - w) < .5) return;
    t.animate([{ transform: 'translate(' + dx + 'px,' + dy + 'px) scaleX(' + (prev.width / w) + ')' }, { transform: 'none' }],
      { duration: 220, easing: SPRING });
  };

  // Count a number to its new value. `key` remembers the last value across re-renders, so only a real
  // change animates; from: start value for the first time this key is seen (default: no animation).
  // fmt(n) -> string. The element keeps tabular figures so its width does not jitter.
  var last = {}, raf = {};
  NB.count = function (el, key, to, fmt, opts) {
    opts = opts || {}; fmt = fmt || function (n) { return String(Math.round(n)); };
    var from = key in last ? last[key] : opts.from;
    last[key] = to;
    if (raf[key]) { cancelAnimationFrame(raf[key].id); from = raf[key].cur; raf[key] = null; }
    if (from == null || from === to || reduced() || typeof to !== 'number' || !isFinite(to)) { el.textContent = fmt(to); return; }
    var t0 = now(), dur = opts.dur || 420, st = raf[key] = { cur: from, id: 0 };
    (function step() {
      var p = Math.min(1, (now() - t0) / dur), e = 1 - Math.pow(1 - p, 4);
      st.cur = from + (to - from) * e;
      if (!el.isConnected) { raf[key] = null; return; }
      el.textContent = fmt(p < 1 ? st.cur : to);
      if (p < 1) st.id = requestAnimationFrame(step); else raf[key] = null;
    })();
  };
  NB.forget = function (prefix) { for (var k in last) if (!prefix || k.indexOf(prefix) === 0) delete last[k]; };

  // Keycap feedback: every <kbd> (or .k chip) under `root` whose text is `label` dips for a moment.
  NB.press = function (label, root) {
    var list = (root || D).querySelectorAll('kbd,.k'), hit = false;
    for (var i = 0; i < list.length; i++) {
      var k = list[i];
      if (k.textContent.trim() !== label) continue;
      hit = true;
      k.classList.remove('hit'); void k.offsetWidth; k.classList.add('hit');
      (function (k) { setTimeout(function () { k.classList.remove('hit'); }, 260); })(k);
    }
    return hit;
  };

  // Confirmation at the place of the action: swap an icon button's glyph for a check that pops, then back.
  var CHECK = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m3.5 8.5 3 3 6-7"/></svg>';
  NB.confirm = function (el, ms) {
    if (!el) return;
    if (el._nbOld == null) el._nbOld = el.innerHTML;
    clearTimeout(el._nbT);
    el.innerHTML = CHECK; el.classList.add('ok');
    if (el.firstChild && !reduced()) el.firstChild.classList.add('nb-pop');
    el._nbT = setTimeout(function () { if (el.isConnected) el.innerHTML = el._nbOld; el.classList.remove('ok'); el._nbOld = null; }, ms || 900);
  };
})();
