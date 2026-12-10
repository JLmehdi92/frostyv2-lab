(function () {
  'use strict';

  var w = window;
  var doc = document;
  var html = doc.documentElement;
  var root = doc.querySelector('.page');
  html.classList.add('js', 'js-ready');
  var revealedEarly = !html.classList.contains('pre');
  if (!root) { html.classList.remove('pre'); return; }

  var L = { users: [], chat: [] };
  try {
    var cfg = doc.getElementById('i18n');
    if (cfg) {
      var o = JSON.parse(cfg.textContent);
      for (var k in o) L[k] = o[k];
    }
  } catch (e) {}

  var gsap = w.gsap;
  var ST = w.ScrollTrigger;
  if (gsap && ST) gsap.registerPlugin(ST);
  var finePointer = !!(w.matchMedia && w.matchMedia('(hover: hover) and (pointer: fine)').matches);
  var toArr = function (l) { return Array.prototype.slice.call(l); };
  var rnd = function (a, b) { return a + Math.random() * (b - a); };
  var pick = function (a) { return a[Math.floor(Math.random() * a.length)]; };

  var tgl = doc.querySelector('.tgl');
  var themeMetas = toArr(doc.querySelectorAll('meta[name="theme-color"]'));
  var schemeMeta = doc.querySelector('meta[name="color-scheme"]');
  var themeT = 0;
  if (tgl) {
    tgl.addEventListener('click', function () {
      var light = root.classList.contains('theme-light');
      root.classList.add('theming');
      root.classList.toggle('theme-light', !light);
      tgl.setAttribute('aria-pressed', light ? 'false' : 'true');
      var bg = light ? '#0A0A0A' : '#F8F8F8';
      try {
        doc.body.style.transition = 'background-color .3s ease';
        doc.body.style.backgroundColor = bg;
      } catch (e) {}
      themeMetas.forEach(function (m) { m.setAttribute('content', bg); });
      if (schemeMeta) schemeMeta.setAttribute('content', light ? 'dark' : 'light');
      if (themeT) clearTimeout(themeT);
      themeT = setTimeout(function () { root.classList.remove('theming'); }, 380);
      try { doc.dispatchEvent(new CustomEvent('onset:theme', { detail: { light: !light } })); } catch (e) {}
    });
  }

  var onVisible = function (el, cb, margin) {
    if (!el) return;
    if (!w.IntersectionObserver) { cb(true); return; }
    new IntersectionObserver(function (en) { cb(en[en.length - 1].isIntersecting); }, { rootMargin: margin || '0px' }).observe(el);
  };

  var hero = doc.getElementById('hero');
  var cloud = hero ? hero.querySelector('.cloud') : null;
  var layers = cloud ? toArr(cloud.querySelectorAll('.cl-l')) : [];
  var P = { tx: 0, ty: 0, x: 0, y: 0, sy: 0, on: true, raf: 0 };
  var paintCloud = function () {
    P.raf = 0;
    P.x += (P.tx - P.x) * 0.08;
    P.y += (P.ty - P.y) * 0.08;
    var sy = Math.min(w.scrollY || 0, 900);
    for (var i = 0; i < layers.length; i++) {
      var d = parseFloat(layers[i].getAttribute('data-depth')) || 0;
      layers[i].style.transform = 'translate3d(' + (P.x * 18 * d).toFixed(2) + 'px,' + (P.y * 12 * d - sy * 0.14 * d).toFixed(2) + 'px,0)';
    }
    if (P.on && (Math.abs(P.tx - P.x) > 0.002 || Math.abs(P.ty - P.y) > 0.002 || sy !== P.sy)) P.raf = requestAnimationFrame(paintCloud);
    P.sy = sy;
  };
  var wakeCloud = function () { if (!P.raf && P.on) P.raf = requestAnimationFrame(paintCloud); };
  if (cloud) {
    if (finePointer) {
      hero.addEventListener('pointermove', function (e) {
        P.tx = (e.clientX / w.innerWidth - 0.5) * 2;
        P.ty = (e.clientY / w.innerHeight - 0.5) * 2;
        wakeCloud();
      });
      hero.addEventListener('pointerleave', function () { P.tx = 0; P.ty = 0; wakeCloud(); });
    }
    w.addEventListener('scroll', wakeCloud, { passive: true });
    var heroApply = function () {
      var off = !P.vis || doc.hidden;
      hero.classList.toggle('is-off', off);
      P.on = !off;
      if (!off) wakeCloud();
    };
    P.vis = true;
    onVisible(hero, function (v) { P.vis = v; heroApply(); });
    doc.addEventListener('visibilitychange', heroApply);
  }

  var heroIn = function () {
    if (!gsap || !hero) return;
    var tl = gsap.timeline({ defaults: { ease: 'expo.out' } });
    var icon = hero.querySelector('.cl-icon');
    var ems = toArr(hero.querySelectorAll('.em-c'));
    if (icon) {
      var ir = icon.getBoundingClientRect();
      var ix = ir.left + ir.width / 2, iy = ir.top + ir.height / 2;
      var shown = ems.filter(function (e) { return e.offsetParent !== null; });
      shown.forEach(function (e) {
        var r = e.getBoundingClientRect();
        var inner = e.firstElementChild;
        gsap.set(inner, { x: ix - (r.left + r.width / 2), y: iy - (r.top + r.height / 2), scale: 0.2, opacity: 0 });
      });
      tl.from(icon, { scale: 0.6, opacity: 0, duration: 0.9, ease: 'back.out(2.2)' }, 0);
      tl.to(shown.map(function (e) { return e.firstElementChild; }), { x: 0, y: 0, scale: 1, opacity: 1, duration: 1.3, stagger: { each: 0.03, from: 'random' } }, 0.25);
    }
    tl.from(hero.querySelectorAll('.hx-h1 .li'), { yPercent: 110, duration: 1.1, stagger: 0.09 }, 0.15);
    tl.from(hero.querySelectorAll('.hx-sub, .hx-copy .stores, .credit'), { y: 18, opacity: 0, duration: 0.9, stagger: 0.08 }, 0.45);
  };

  var reveals = function () {
    if (!gsap || !ST) return;
    var rv = toArr(doc.querySelectorAll('.rv'));
    gsap.set(rv, { opacity: 0, y: 28 });
    ST.batch(rv, { start: 'top 90%', once: true, onEnter: function (b) { gsap.to(b, { opacity: 1, y: 0, duration: 0.9, ease: 'expo.out', stagger: 0.08, overwrite: true }); } });
    var pills = toArr(doc.querySelectorAll('.ft-p'));
    gsap.set(pills, { opacity: 0, y: 14, scale: 0.96 });
    ST.batch(pills, { start: 'top 94%', once: true, onEnter: function (b) { gsap.to(b, { opacity: 1, y: 0, scale: 1, duration: 0.6, ease: 'back.out(1.8)', stagger: 0.025, overwrite: true }); } });
  };

  var segs = {};
  var placeKnob = function (g) {
    var on = g.querySelector('button[aria-pressed="true"]');
    var knob = g.querySelector('.seg-k');
    if (!on || !knob) return;
    knob.style.width = on.offsetWidth + 'px';
    knob.style.transform = 'translateX(' + on.offsetLeft + 'px)';
  };
  var setSeg = function (name, v) {
    var g = segs[name];
    if (!g) return;
    toArr(g.querySelectorAll('button')).forEach(function (b) { b.setAttribute('aria-pressed', b.getAttribute('data-v') === String(v) ? 'true' : 'false'); });
    placeKnob(g);
  };
  toArr(doc.querySelectorAll('.seg-b')).forEach(function (g) {
    segs[g.getAttribute('data-seg')] = g;
    placeKnob(g);
    if (w.ResizeObserver) new ResizeObserver(function () { placeKnob(g); }).observe(g);
  });
  if (doc.fonts && doc.fonts.ready) doc.fonts.ready.then(function () { for (var n in segs) placeKnob(segs[n]); });

  var emoteMap = {};
  toArr(doc.querySelectorAll('.eg-it')).forEach(function (b) {
    var n = b.getAttribute('data-n');
    var im = b.querySelector('img');
    if (n && im && !emoteMap[n]) emoteMap[n] = { src: im.getAttribute('src'), w: +im.getAttribute('width'), h: +im.getAttribute('height') };
  });

  var initDemo = function () {
    var box = doc.getElementById('dm');
    var list = doc.getElementById('dc-list');
    if (!box || !list) return;
    var NS = 'http://www.w3.org/2000/svg';
    var mk = function (tag, a, p) {
      var e = doc.createElementNS(NS, tag);
      for (var k in a) e.setAttribute(k, a[k]);
      if (p) p.appendChild(e);
      return e;
    };

    var LOOP = 14, SPAM = 1.1, MENTION = 8.6;
    var D = { em: true, t: 0, last: 0, raf: 0, vis: false, script: [], si: 0 };

    var renderText = function (el, m) {
      var span = el.querySelector('.dc-t');
      if (!span) return;
      while (span.firstChild) span.removeChild(span.firstChild);
      var parts = m.text.split(' ');
      parts.forEach(function (p, i) {
        if (i) span.appendChild(doc.createTextNode(' '));
        var e = emoteMap[p];
        if (e && D.em) {
          var im = doc.createElement('img');
          im.src = e.src; im.alt = p; im.width = e.w; im.height = e.h; im.decoding = 'async';
          span.appendChild(im);
        } else if (e) {
          var b = doc.createElement('span');
          b.className = 'dc-w';
          b.textContent = p;
          span.appendChild(b);
        } else {
          span.appendChild(doc.createTextNode(p));
        }
      });
    };
    var addRow = function (m) {
      var li = doc.createElement('li');
      li.className = 'dc-row in' + (m.sys ? ' dc-sys' : '') + (m.men ? ' dc-men' : '');
      if (m.sys) {
        li.textContent = m.text;
      } else {
        (m.badges || []).forEach(function (bd) {
          var s2 = doc.createElement('span');
          s2.className = 'dc-b dc-b-' + bd;
          var sv = mk('svg', { 'aria-hidden': 'true' });
          mk('use', { href: '#b-' + bd }, sv);
          s2.appendChild(sv);
          li.appendChild(s2);
        });
        var u = doc.createElement('span');
        u.className = 'dc-u dc-u' + m.color;
        u.textContent = m.user;
        li.appendChild(u);
        li.appendChild(doc.createTextNode(': '));
        var t = doc.createElement('span');
        t.className = 'dc-t';
        li.appendChild(t);
        li._m = m;
        renderText(li, m);
      }
      list.appendChild(li);
      while (list.children.length > 28) list.removeChild(list.firstChild);
      return li;
    };
    var users = (L.users || []).filter(function (u) { return u[0] !== 'mod_tilly'; });
    var said = function (text) {
      var u = pick(users);
      return { user: u[0], color: u[1], badges: u[2], text: text };
    };
    var bag = {};
    var draw = function (name) {
      if (!bag[name] || !bag[name].length) bag[name] = (L[name] || []).slice().sort(function () { return Math.random() - 0.5; });
      return bag[name].pop() || '';
    };
    var spamRow = null;
    var build = function () {
      var ev = [];
      spamRow = null;
      for (var t = 0.4; t < LOOP; t += rnd(0.75, 1.35)) ev.push({ at: t, k: 'chat' });
      ev.push({ at: SPAM, k: 'spam' }, { at: SPAM + 1.3, k: 'del' }, { at: SPAM + 1.8, k: 'timeout' }, { at: MENTION, k: 'mention' });
      ev.sort(function (a, b) { return a.at - b.at; });
      D.script = ev;
      D.si = 0;
    };
    var fire = function (e) {
      if (e.k === 'chat') addRow(said(draw('chat')));
      else if (e.k === 'spam') spamRow = addRow({ user: 'spamacct42', color: 8, badges: [], text: L.spam || '' });
      else if (e.k === 'del') {
        if (spamRow && spamRow.parentNode) {
          spamRow.classList.add('dc-del');
          var tag = doc.createElement('span');
          tag.className = 'dc-tag';
          tag.textContent = L.deleted || '';
          spamRow.appendChild(tag);
        }
      } else if (e.k === 'timeout') {
        if (spamRow && spamRow.parentNode) addRow({ sys: true, text: L.timeout || '' });
      }
      else if (e.k === 'mention') addRow({ user: 'dustbunny', color: 5, badges: ['vip'], text: L.mention || '', men: true });
    };
    var frame = function (now) {
      D.raf = 0;
      if (!D.vis || doc.hidden) return;
      var dt = Math.min(0.05, Math.max(0, (now - D.last) / 1000));
      D.last = now;
      D.t += dt;
      if (D.t >= LOOP) {
        D.t = 0;
        build();
      }
      while (D.si < D.script.length && D.script[D.si].at <= D.t) fire(D.script[D.si++]);
      D.raf = requestAnimationFrame(frame);
    };
    var run = function () {
      if (D.raf || !D.vis || doc.hidden) return;
      D.last = performance.now();
      D.raf = requestAnimationFrame(frame);
    };
    if (segs.em) toArr(segs.em.querySelectorAll('button')).forEach(function (b) {
      b.addEventListener('click', function () {
        var v = +b.getAttribute('data-v');
        setSeg('em', v);
        D.em = v === 1;
        box.classList.toggle('no-em', !D.em);
        toArr(list.children).forEach(function (li) { if (li._m) renderText(li, li._m); });
      });
    });
    for (var pre = 0; pre < 12; pre++) addRow(said(draw('chat'))).classList.remove('in');
    build();
    onVisible(box, function (v) { D.vis = v; run(); }, '80px');
    doc.addEventListener('visibilitychange', run);
  };

  var initRow = function () {
    toArr(doc.querySelectorAll('.sc-row, .sc-tabs')).forEach(function (row) {
      var check = function () {
        if (row.scrollWidth > row.clientWidth + 1) row.setAttribute('tabindex', '0');
        else row.removeAttribute('tabindex');
      };
      check();
      if (w.ResizeObserver) new ResizeObserver(check).observe(row);
      else w.addEventListener('resize', check);
    });
  };

  var initTips = function () {
    var tip = doc.getElementById('eg-tip');
    var grid = doc.getElementById('eg-grid');
    if (!tip || !grid) return;
    var nameEl = tip.querySelector('b'), srcEl = tip.querySelector('span');
    var cur = null, shownAt = 0;
    var place = function (b) {
      var r = b.getBoundingClientRect();
      var tw = tip.offsetWidth;
      var x = Math.max(8 + tw / 2, Math.min(w.innerWidth - 8 - tw / 2, r.left + r.width / 2));
      tip.style.left = x + 'px';
      tip.style.top = r.top + 'px';
    };
    var show = function (b) {
      if (cur && cur !== b) cur.classList.remove('is-on');
      cur = b;
      b.classList.add('is-on');
      nameEl.textContent = b.getAttribute('data-n');
      srcEl.textContent = b.getAttribute('data-s');
      place(b);
      tip.classList.add('show');
    };
    var hide = function () {
      if (cur) cur.classList.remove('is-on');
      cur = null;
      tip.classList.remove('show');
    };
    var its = toArr(grid.querySelectorAll('.eg-it'));
    its.forEach(function (b) {
      b.removeAttribute('title');
      b.addEventListener('pointerenter', function (e) { if (e.pointerType === 'mouse') show(b); });
      b.addEventListener('pointerleave', function (e) { if (e.pointerType === 'mouse') hide(); });
      b.addEventListener('focus', function () { show(b); shownAt = Date.now(); });
      b.addEventListener('blur', hide);
      b.addEventListener('click', function () { if (cur === b && Date.now() - shownAt > 400 && !b.matches(':focus-visible')) hide(); else show(b); });
    });
    w.addEventListener('scroll', function () {
      if (!cur) return;
      if (cur.matches(':focus-visible')) place(cur);
      else hide();
    }, { passive: true });
    doc.addEventListener('keydown', function (e) { if (e.key === 'Escape') hide(); });
  };

  if (w.Lenis && ST && finePointer) {
    try {
      var lenis = new w.Lenis({ lerp: 0.1, smoothWheel: true });
      lenis.on('scroll', ST.update);
      var lenisOn = false;
      var lenisTick = function () {
        lenis.raf(performance.now());
        if (!lenis.isScrolling) { gsap.ticker.remove(lenisTick); lenisOn = false; }
      };
      var lenisWake = function () {
        if (lenisOn) return;
        lenisOn = true;
        lenis.raf(performance.now());
        gsap.ticker.add(lenisTick);
      };
      lenis.on('virtual-scroll', lenisWake);
      w.addEventListener('wheel', lenisWake, { passive: true });
      gsap.ticker.lagSmoothing(0);
      toArr(doc.querySelectorAll('a[href^="#"]')).forEach(function (a) {
        a.addEventListener('click', function (e) {
          var id = a.getAttribute('href');
          var t = id.length > 1 ? doc.querySelector(id) : null;
          if (!t && id !== '#top') return;
          e.preventDefault();
          lenis.raf(performance.now());
          lenis.scrollTo(id === '#top' ? 0 : t, { offset: -72 });
          lenisWake();
          if (t) {
            if (!t.hasAttribute('tabindex')) t.setAttribute('tabindex', '-1');
            try { t.focus({ preventScroll: true }); } catch (er) { t.focus(); }
          }
          try { if (location.hash !== id) history.pushState(null, '', id); } catch (er) {}
        });
      });
    } catch (e) {}
  }
  if (ST) ST.config({ ignoreMobileResize: true });

  if (!revealedEarly) { reveals(); heroIn(); }
  html.classList.remove('pre');
  wakeCloud();
  initDemo();
  initRow();
  initTips();
  if (ST) {
    var refresh = function () { if (w.ScrollTrigger) w.ScrollTrigger.refresh(); };
    if (doc.fonts && doc.fonts.ready) doc.fonts.ready.then(refresh);
    w.addEventListener('load', refresh);
  }
})();
