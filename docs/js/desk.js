// A small desktop where Pip takes the visitor's own pointer and carries it back to the letter, as in the app (Sources/Focus.swift, Carry.swift, Block.swift).
// Inside the toy the real cursor is hidden and a drawn one moves exactly as it would, so that Pip can take hold of it.
import { Ball, clamp, mix, smooth, still, turning, wake, isHat } from './ball.js';
import { Clock } from './clock.js';
import art from './art.js';

/// Everything it says. The rest of the words are in the page itself.
const words = {
  start: 'Try the play button in the Dock.',
  asks: 'Do you need this for work?',
  fine: 'All yours. I won’t ask again today.',
  comes: 'Choo choooo!',
  holds: 'Next stop, your letter!',
  free: 'You’ve got it.',
  back: 'You’re here! I saved your spot.',
  self: 'Welcome back.',
  blocked: 'Blocked. Write your own reminder.',
  yes: 'Yes, it’s fine today', no: 'No, take me back to work', // read aloud only
  question: p => `${p} for work?`,
  titles: ['Pip to the rescue!', 'I saved your spot.', 'Room for two!'],
  waits: p => `Let’s come back to ${p} later.`,
};
/// The timer on the desk: an example, until the visitor starts one of their own on the first screen.
const example = { text: '19 min', part: .73, aim: 'write a letter', over: false }, running = { ...example };
/// Where the tail of the pointer is from its tip: that is what he holds.
const TAIL = { x: 10.6, y: 25 };
const hyp = Math.hypot;

export default function (el, page) {
  const $ = q => el.querySelector(q), all = q => [...el.querySelectorAll(q)];
  const toy = $('.toy'), work = $('.work'), away = $('.away'), timer = $('.timer'), seat = $('.seat'), say = $('.say'), hand = $('.hand'), arrow = $('.arrow'), shade = $('.shade'), line = $('.line'), q = $('.q');
  const tiles = all('.tile'), key = $('.keys button'), caret = $('.caret'), typed = all('.typed span'), reminder = $('textarea');
  furnish(el, page);
  const face = new Clock(running); timer.prepend(face.el);
  let plain = true; const wear = now => { plain = now === running; face.set(now); };
  page.started = mine => { Object.assign(running, mine ? { text: mine.text, part: mine.part, aim: mine.aim } : example); if (plain) face.set(running); };
  const pip = new Ball({ mood: 'happy', label: 'Pip, waiting on the timer' }); seat.append(pip.el);
  page.seat(seat, pip, { high: .24, low: .8, arrive, rest });

  // MARK: Where things are, in the toy's own pixels

  let W = 1, H = 1, left = 0, top = 0, home = { x: 0, y: 0 }, r = 48;
  const spotOf = e => { let x = 0, y = 0, n = e; while (n && n !== toy) { x += n.offsetLeft; y += n.offsetTop; n = n.offsetParent; } return { x, y, w: e.offsetWidth, h: e.offsetHeight }; };
  const middle = e => { const s = spotOf(e); return { x: s.x + s.w / 2, y: s.y + s.h / 2 }; };
  function measure() {
    const b = toy.getBoundingClientRect(); left = b.left + scrollX; top = b.top + scrollY; W = toy.clientWidth; H = toy.clientHeight;
    home = middle(seat); r = seat.offsetWidth / 2; write(); if (!hand.busy && !mine) rest_pointer(); stand();
  }
  /// Where the letter stopped, which is where he brings you.
  let end = { x: 0, y: 0 };
  function write() {
    const last = typed.filter(s => s.classList.contains('on')).pop() || typed[0].previousSibling, range = document.createRange(), sheet = $('.sheet').getBoundingClientRect();
    range.selectNodeContents(last); const all = range.getClientRects(), b = all[all.length - 1]; if (!b) return;
    const x = b.right - sheet.left + 2, y = b.top - sheet.top; caret.style.transform = `translate(${x}px,${y}px)`;
    const s = spotOf($('.sheet')); end = { x: clamp(s.x + x + 9, 60, W < 520 ? W * .34 : W - 60), y: s.y + y + b.height * 1.28 };
  }

  // MARK: Time. Everything runs on one loop, so nothing happens while nobody can see it.

  let on = false, here = false, due = [], idle = 0;
  const after = (t, run, group = 'scene') => { due.push({ t, run, group }); stir(); };
  const forget = group => { due = due.filter(d => group && d.group !== group); };
  const loop = { step(dt) {
    for (const d of due.filter(d => (d.t -= dt) <= 0)) if (due.includes(d)) { due = due.filter(o => o !== d); d.run(); }
    for (let t = dt; t > 0; t -= .004) { const d = Math.min(t, .004); carry(d); body(d); }
    pointer(dt); draw();
    return due.length || pipBusy() || pointerBusy() ? undefined : false;
  } };
  const stir = () => { if (on) wake(loop); };

  // MARK: The pointer

  let mine = false;                                   // the visitor's own mouse is in the toy
  const P = { x: 0, y: 0 }, real = { x: 0, y: 0, cx: 0, cy: 0 };
  let tilt = 0, vtilt = 0, lift = 0, lifted = 0, held = false, merge = 0, glide = null, yank = 0, moved = 9;
  const tug = { x: 0, y: 0 }, A = { x: 0, y: 0, vx: 0, vy: 0 };
  const touchOnly = !matchMedia('(any-hover: hover)').matches;
  const turned = (p, a, k = 1) => ({ x: (p.x * Math.cos(a) - p.y * Math.sin(a)) * k, y: (p.x * Math.sin(a) + p.y * Math.cos(a)) * k });
  const shown = v => hand.classList.toggle('shown', v);
  function rest_pointer() { P.x = end.x; P.y = end.y; shown(touchOnly); point(); }
  const pointerBusy = () => glide || held || merge > 0 || homing > 0 || Math.abs(tilt) > .001 || Math.abs(vtilt) > .01 || Math.abs(lift - lifted) > .002;

  function point() {
    const k = 1 + lift * .16;
    arrow.style.transform = `translate(${P.x}px,${P.y}px) rotate(${tilt}rad) scale(${k})`;
    shade.style.transform = `translate(${P.x + 1 + lift * 9}px,${P.y + 2 + lift * 15}px) rotate(${tilt}rad) scale(${k})`;
    shade.style.opacity = .75 - lift * .3;
  }
  function pointer(dt) {
    moved += dt;
    if (merge > 0 && mine && !held) { // a quick way to where the hand really is
      merge -= dt; const k = 1 - Math.exp(-dt * 26); P.x += (real.x - P.x) * k; P.y += (real.y - P.y) * k;
      if (merge <= 0) { P.x = real.x; P.y = real.y; } hover();
    }
    if (homing > 0) { homing -= dt; const k = 1 - Math.exp(-dt * 30); P.x += (real.x - P.x) * k; P.y += (real.y - P.y) * k; if (homing <= 0) changed(); }
    if (glide) {
      glide.t += dt; const k = clamp(glide.t / glide.long, 0, 1), e = k * k * k * (10 - 15 * k + 6 * k * k), to = glide.to(), bend = Math.sin(e * Math.PI) * glide.bend;
      P.x = mix(glide.x, to.x, e) + bend * glide.ny; P.y = mix(glide.y, to.y, e) - bend * glide.nx; hover();
      if (k >= 1) { const g = glide; glide = null; g.then?.(); }
    }
    if (!held) { for (let t = dt; t > 0; t -= .004) { const d = Math.min(t, .004); vtilt += (-tilt * 260 - vtilt * 17) * d; tilt += vtilt * d; } lifted = 0; }
    lift += (lifted - lift) * (1 - Math.exp(-dt * 16));
    if (!held && lift < .002) lift = 0;
  }
  /// The pointer goes somewhere by itself: by touch, by keyboard, or when nobody plays.
  function goTo(to, then) {
    const at = to(), far = hyp(at.x - P.x, at.y - P.y) || 1; shown(true); hand.busy = true;
    if (still.matches) { Object.assign(P, at); point(); return then?.(); }
    glide = { x: P.x, y: P.y, to, t: 0, long: clamp(.34 + far / 900, .4, .95), bend: Math.min(38, far * .1), nx: (at.x - P.x) / far, ny: (at.y - P.y) / far, then }; stir();
  }

  let over = null, down = null;
  const under = () => { const t = document.elementFromPoint(P.x + left - scrollX, P.y + top - scrollY); return t && toy.contains(t) ? t : null; };
  const button = t => t?.closest('.tile, .q button') || null;
  function hover(t = under()) {
    const b = held ? null : button(t); if (b === over) return;
    over?.classList.remove('over'); over = b; b?.classList.add('over');
  }
  const press = b => { down?.classList.remove('down'); down = b; b?.classList.add('down'); };

  const place = e => { real.cx = e.clientX; real.cy = e.clientY; return { x: e.clientX + scrollX - left, y: e.clientY + scrollY - top }; };
  const hide = v => { document.documentElement.style.cursor = v ? 'none' : ''; };
  let loose = 0, homing = 0;                          // how much further the hand may go outside the toy while the drawn one is still in it
  function move(e, inside, byHand = true) {
    const at = place(e), dx = at.x - real.x, dy = at.y - real.y, d = hyp(dx, dy); real.x = at.x; real.y = at.y; real.in = inside;
    if (byHand && d && (inside || mine)) { moved = 0; touched(); }
    if (held) { if (byHand && holding()) pull(dx, dy, d); return; }
    if (!mine) {
      if (!inside) return;
      mine = true; toy.classList.add('mouse'); glide = null; homing = 0;
      // Already drawn somewhere: it comes to the hand at once.
      if (hand.classList.contains('shown') && !still.matches) merge = .16; else { P.x = at.x; P.y = at.y; }
      shown(true); hand.busy = true; wakeUp();
    } else if (merge <= 0) {
      if (glide) { glide = null; press(null); }
      // It carries on from where he put it. The way between the two closes as you move, too smoothly to notice.
      P.x += dx; P.y += dy; const gx = at.x - P.x, gy = at.y - P.y, gap = hyp(gx, gy);
      if (gap > .5) { const s = Math.min(gap, d * .08 + Math.max(0, (dx * gx + dy * gy) / gap) * .6); P.x += gx / gap * s; P.y += gy / gap * s; } else { P.x = at.x; P.y = at.y; }
      const x = clamp(P.x, 0, W), y = clamp(P.y, 0, H), edge = x !== P.x || y !== P.y;
      if (inside) loose = 280; else { loose -= d; if (edge || loose < 0 || gap < 12 || !byHand) return leave(); }
      if (!inside || gap > 12) { P.x = x; P.y = y; }
    }
    hide(!inside); hover(); point(); watch(); stir();
  }
  /// Out of the toy: the drawn one goes to where the real one is, and there they change places.
  function leave() {
    mine = false; toy.classList.remove('mouse'); hover(null); press(null); merge = 0; loose = 0;
    if (touchOnly) return hide(false);
    if (hyp(P.x - real.x, P.y - real.y) < 12 || still.matches) { hide(false); shown(false); hand.busy = false; return; }
    homing = .13; hide(true); stir();
  }
  function changed() { homing = 0; hide(false); if (mine) return; shown(false); hand.busy = false; }
  addEventListener('pointermove', e => { if (on && e.pointerType !== 'touch') move(e, toy.contains(e.target)); }, { passive: true });
  document.documentElement.addEventListener('pointerleave', e => { if (on && mine && !held && e.pointerType !== 'touch') { real.x = P.x; real.y = P.y; leave(); } });
  addEventListener('scroll', () => { if (on && mine && !held) { const x = real.cx + scrollX - left, y = real.cy + scrollY - top; move({ clientX: real.cx, clientY: real.cy }, x >= 0 && y >= 0 && x <= W && y <= H, false); } }, { passive: true });

  // Presses go to what the drawn pointer is on, not to where the hidden one happens to be.
  let kind = 'mouse';
  const apart = e => mine && kind !== 'touch' && (held || !toy.contains(e.target) || hyp(P.x - real.x, P.y - real.y) > 1);
  addEventListener('pointerdown', e => {
    kind = e.pointerType; if (!on) return; const inToy = toy.contains(e.target); if (inToy || mine) touched();
    if (kind === 'touch') return;
    if (holding()) { yank += 110; strainMore(); return; }
    if (mine && merge > 0) { merge = 0; P.x = real.x; P.y = real.y; point(); }
    if (mine) press(button(under()));
  }, true);
  addEventListener('mousedown', e => {
    if (!on || !apart(e)) return; e.preventDefault(); e.stopPropagation(); if (held) return;
    const t = under(); if (t === reminder) { reminder.focus(); reminder.setSelectionRange(999, 999); } else if (document.activeElement === reminder) reminder.blur();
  }, true);
  addEventListener('pointerup', () => press(null)); addEventListener('pointercancel', () => press(null));
  addEventListener('click', e => {
    if (!on) return; const byHand = e.detail !== 0, how = !byHand ? 'keys' : kind === 'touch' ? 'touch' : 'mouse'; let t = toy.contains(e.target) ? e.target : null;
    if (byHand && apart(e)) { e.preventDefault(); e.stopPropagation(); t = held ? null : under(); }
    if (t) { touched(); act(t, how); }
  }, true);
  addEventListener('keydown', e => { if (on && e.key === 'Escape' && holding()) letGo(1, 0); });
  function act(t, how) {
    if (t.closest('.yes')) return answer(true);
    if (t.closest('.no')) return answer(false);
    const tile = t.closest('.tile');
    if (tile) return tile.dataset.place ? visit(tile, how) : back();
    if (t.closest('.work')) return back();
    if (t.closest('.seat') && stage === 'home') { wakeUp(); pip.poke(clamp((P.x - home.x) / r, -1, 1), clamp((P.y - home.y) / r, -1, 1)); }
    if (t.closest('.away') && front !== 'away') visit(tiles.find(b => b.dataset.place === where), 'mouse');
  }

  // MARK: Windows

  let front = 'work', where = null, drifts = 0;
  const excused = new Set(), marked = new Set();
  function raise(e) { for (const w of [work, away]) w.classList.toggle('front', w === e); front = e === work ? 'work' : 'away'; $('.menu b').textContent = e === work ? 'Letter' : where; }
  const lay = () => { const b = middle(tiles.find(t => t.dataset.place === where)), w = spotOf(away); return `translate(${b.x - w.x - w.w / 2}px,${b.y - w.y - w.h / 2}px) scale(.12)`; };
  const spring = 'cubic-bezier(.2,1.25,.35,1)', out = 'cubic-bezier(.2,.8,.2,1)', behind = 'translate(16px,12px) scale(.965)';
  const anim = (e, frames, long, easing = out) => still.matches ? null : e.animate(frames, { duration: long, easing });
  function open(tile) {
    const p = tile.dataset.place, again = where === p && away.classList.contains('open'); where = p;
    away.getAnimations().forEach(a => a.cancel());
    all('.scene').forEach(s => s.classList.toggle('shown', s.classList.contains(tile.dataset.scene)));
    $('.away .name').textContent = p; away.classList.add('open'); away.inert = false; away.style.transform = 'none'; raise(away); over?.classList.remove('over');
    if (again) anim(away, [{ transform: behind }, { transform: 'none' }], 240); else anim(away, [{ transform: lay(), opacity: 0 }, { opacity: 1, offset: .3 }, { transform: 'none', opacity: 1 }], 420, 'cubic-bezier(.2,1.12,.3,1)');
    anim(tile, [{ translate: 'none' }, { translate: '0 -16px', easing: 'ease-in' }, { translate: 'none' }], 420);
  }
  /// Your work comes to the front, and the other one stays behind it, still open.
  function toWork() {
    if (front === 'work') return; away.style.transform = behind; $('.block').contains(document.activeElement) && document.activeElement.blur();
    const a = anim(away, [{ transform: 'none' }, { transform: 'translate(74px,30px) scale(.97)', easing: 'cubic-bezier(.4,0,.3,1)' }, { transform: behind }], 460);
    anim(work, [{ transform: 'none' }, { transform: 'scale(1.018)' }, { transform: 'none' }], 460);
    if (a) after(.17, () => raise(work), 'window'); else raise(work);
  }
  function shut() { if (!away.classList.contains('open')) return; const a = anim(away, [{ opacity: 1 }, { opacity: 0, transform: `${behind} scale(.94)` }], 180); const end = () => { away.classList.remove('open'); away.inert = true; }; raise(work); if (a) a.onfinish = end; else end(); }
  /// Every time you are back, the letter gets a little further.
  function further() { const next = typed.find(s => !s.classList.contains('on')); if (next) { next.classList.add('on'); write(); } }

  // MARK: What happens

  const tell = t => { if (line.textContent !== t) { line.textContent = t; anim(line, [{ opacity: 0, transform: 'translateY(5px)' }, { opacity: 1, transform: 'none' }], 260); } };
  function touched() { idle = 0; forget('idle'); lonely = false; line.setAttribute('aria-live', 'polite'); }
  let lonely = false, played = false;
  function wakeUp() { if (pip.mood === 'rest' && stage === 'home') pip.face('work'); }

  /// Someone presses a tile.
  function visit(tile, how) {
    if (holding() || !tile) return;
    if (how !== 'mouse') { const m = () => middle(tile); return goTo(() => { const c = m(); return { x: c.x - 4, y: c.y + 2 }; }, () => { press(tile); after(.1, () => press(null), 'hand'); drift(tile, how); }); }
    drift(tile, how);
  }
  function drift(tile, how) {
    const p = tile.dataset.place; clear(); open(tile); if (!pipOut()) pip.look(...towards(away));
    if (tile.dataset.scene === 'block') return blocked();
    if (stage === 'page') homeward();
    if (excused.has(p)) return tell(words.fine);
    if (!here) return;
    if (marked.has(p)) { tell(words.comes); return after(stage === 'home' ? .75 : .3, () => fetch(p)); }
    after(stage === 'home' ? .5 : .9, () => ask(p, how));
  }
  const slow = how => how === 'keys' ? 7 : 2.7;
  function ask(p, how) {
    if (stage !== 'home') return after(.2, () => ask(p, how));
    tell(words.asks); q.firstChild.textContent = words.question(p); wear({ text: '', aim: '' }); timer.classList.add('asks'); q.inert = false; $('.yes').setAttribute('aria-label', words.yes); $('.no').setAttribute('aria-label', words.no);
    pip.face('doubt'); pip.look(...towards(away)); if (!still.matches) { pip.hop(.14); dip.v += 60; }
    asked = p; after(slow(how), () => answer(false, true));
  }
  let asked = null;
  function unask() { asked = null; timer.classList.remove('asks'); q.inert = true; wear(running); }
  function answer(yes, ignored) {
    const p = asked; if (!p) return; forget('scene'); unask();
    if (yes) { excused.add(p); pip.face('happy'); after(1, () => settle()); pip.look(0, 0); return tell(words.fine); }
    if (!ignored) marked.add(p); fetch(p);
  }
  function settle() { if (stage === 'home' && !asked) { pip.face('work'); watch(); } }
  /// Back by yourself: nothing to do for him.
  function back() {
    if (holding() || front === 'work') return; clear(); toWork(); further();
    if (pipOut()) homeward(); else { pip.face('happy'); after(1, settle); }
    tell(words.self);
  }
  /// Whatever was about to happen does not.
  function clear() { forget('scene'); if (asked) unask(); hideWords(); }

  function blocked() { tell(words.blocked); if (!here) return; after(.36, () => toPage()); }
  key.addEventListener('click', () => {
    touched(); if (holding() || glide) return; clear(); if (stage === 'fetch') homeward();
    visit(tiles.find(b => b.dataset.scene === 'block'), 'touch');
  });

  // MARK: Pip

  /// home: on the timer. page: standing in the blocked page. The others are on the way.
  let stage = 'home', act_ = null;
  const B = { x: 0, y: 0, vx: 0, vy: 0, up: 0 }, dip = { y: 0, v: 0 }; let wobble = 0;
  const pipOut = () => stage !== 'home', holding = () => stage === 'grip' || stage === 'haul', pipBusy = () => act_ || Math.abs(dip.y) > .02 || Math.abs(dip.v) > .2 || wobble > 0;
  const towards = e => { const m = middle(e); return [clamp((m.x - home.x) / 420, -1, 1), clamp((m.y - home.y) / 300, -1, 1)]; };
  /// He keeps an eye on the pointer.
  function watch() { if (stage === 'home' && !asked && here && (mine || glide)) pip.look(clamp((P.x - home.x) / 460, -1, 1), clamp((P.y - home.y) / 320, -1, 1)); }

  function draw() {
    if (stage === 'home') { pip.x = 0; pip.y = dip.y; if (pip.act === null && !act_) pip.up = 0; }
    else { pip.x = B.x - home.x; pip.y = B.y - home.y; if (!pip.act) pip.up = B.up / (2 * pip.r); }
    pip.el.style.scale = B.up ? 1 + Math.min(.16, B.up / 900) : 'none';
    timer.style.transform = dip.y || wobble > 0 ? `translateY(${dip.y}px) rotate(${wobble > 0 ? Math.sin(wobble * 34) * wobble * 1.6 : 0}deg)` : 'none';
    pip.draw(); if (pipBusy() || pipOut()) wake(pip);
    if (held) { const t = turned(TAIL, tilt, 1 + lift * .16); P.x = A.x - t.x; P.y = A.y - t.y; }
    point(); bubble();
  }
  function outside() { toy.classList.add('out'); const w = page.outfit().wear, hats = w.filter(isHat); pip.dress({ wear: w.filter(n => !isHat(n)) }); if (hats.length) putHat(hats[0]); }
  let hat = null;
  /// Nothing on the head when he carries something there, so his hat waits on the timer.
  function putHat(name) {
    hat?.remove(); const [x, y, w, h] = art.wear[name]; hat = document.createElement('img'); hat.className = 'hat'; hat.alt = ''; hat.src = new URL(`../img/pip/wear-${name}.webp`, import.meta.url).href;
    hat.style.cssText = `left:${50 + x * 50}%;top:${50 + y * 50}%;width:${w * 50}%`; seat.prepend(hat);
    const fall = (1 - y - h) * r - 2; hat.style.transform = `translateY(${fall}px)`;
    anim(hat, [{ transform: 'translateY(-14px) rotate(-7deg)' }, { transform: `translateY(${fall}px)`, easing: 'ease-out' }, { transform: `translateY(${fall - 9}px) rotate(3deg)`, easing: 'ease-in' }, { transform: `translateY(${fall}px)` }], 620, 'cubic-bezier(.5,0,.9,.6)');
  }
  function inside() {
    stage = 'home'; act_ = null; B.up = 0; pip.up = 0; pip.rides = false; pip.x = pip.y = 0; toy.classList.remove('out');
    if (hat) { hat.remove(); hat = null; pip.dress({ wear: page.outfit().wear }, true); }
  }

  /// Up and over, to a place that may still be moving.
  function jump(to, high, long, then, land = 5.5) {
    const from = { x: B.x, y: B.y }; let t = -.13; pip.squash(7); pip.rides = false;
    act_ = d => {
      t += d; if (t < 0) return; const k = Math.min(t / long, 1), at = to(), x = mix(from.x, at.x, k), y = mix(from.y, at.y, smooth(k, -.25, 1.05) * .5 + k * .5); pip.rides = k < .72;
      if (pip.rides) pip.roll((x - B.x) * .55, (y - B.y) * .55); else pip.w = pip.w.map(v => v * .98);
      B.vx = (x - B.x) / d; B.vy = (y - B.y) / d; B.x = x; B.y = y; B.up = high * 4 * k * (1 - k);
      if (k >= 1) { B.up = 0; act_ = null; pip.squash(land); then(); }
    }; stir();
  }
  /// Rolls after something until he is there.
  function roll(to, near, pull, then) {
    let t = 0; pip.rides = true;
    act_ = d => {
      t += d; const at = to(), w = pull + t * 3, gap = hyp(at.x - B.x, at.y - B.y);
      B.vx += ((at.x - B.x) * w * w - 2 * w * B.vx) * d; B.vy += ((at.y - B.y) * w * w - 2 * w * B.vy) * d;
      const v = hyp(B.vx, B.vy), most = 760 + t * 260; if (v > most) { B.vx *= most / v; B.vy *= most / v; }
      B.x += B.vx * d; B.y += B.vy * d; pip.roll(B.vx * d, B.vy * d);
      pip.rides = gap > r * .7; if (gap < near(t)) { act_ = null; pip.rides = false; then(); }
    }; stir();
  }
  const keep = p => ({ x: clamp(p.x, r * .7, W - r * .7), y: clamp(p.y, r, H - r * .86) });
  /// Under the pointer, so that its tail stands on his head.
  const grip = () => keep({ x: P.x + TAIL.x * .4, y: P.y + TAIL.y + r * .86 });

  let from_ = null;
  function fetch(p) {
    if (!here || holding()) return; from_ = p; forget('scene'); wear({ ...running, aim: 'Waiting for you' }); tell(words.comes);
    if (!hand.classList.contains('shown')) { if (!hand.busy) { const m = middle(away); P.x = m.x; P.y = m.y; } shown(true); hand.busy = true; }
    if (still.matches) { stage = 'tell'; outside(); held = false; toWork(); Object.assign(P, end); const g = grip(); B.x = g.x; B.y = g.y; draw(); return speak(); }
    const chase = () => { stage = 'fetch'; pip.face('doubt'); roll(grip, t => 9 + t * 16, 8.5, take); };
    if (stage !== 'home') return chase();
    B.x = home.x; B.y = home.y; stage = 'fetch'; outside(); pip.face('wow');
    const at = { ...B }, land = () => { const g = grip(), d = hyp(g.x - at.x, g.y - at.y), far = Math.min(d, 90 + r); return keep({ x: at.x + (g.x - at.x) / (d || 1) * far, y: at.y + (g.y - at.y) / (d || 1) * far + r * .5 }); };
    jump(land, r * 1.9, .5, chase); after(.13, () => { dip.v += 190; }, 'pip');
  }

  // MARK: The carrying

  let t_ = 0, beat = 0, side = 1, burst = 0, speed = 0; const start = { x: 0, y: 0 }, drag = { x: 0, y: 0 };
  function take() {
    stage = 'grip'; held = true; glide = null; merge = 0; t_ = 0; beat = 0; yank = 0; tug.x = tug.y = 0; hover(null); press(null); hand.busy = true;
    homing = 0; if (mine) hide(true);
    const t = turned(TAIL, tilt, 1 + lift * .16); A.x = P.x + t.x; A.y = P.y + t.y; A.vx = A.vy = 0; start.x = A.x; start.y = A.y; drag.x = B.x; drag.y = B.y;
    B.vx *= .2; B.vy *= .2; lifted = 1; pip.face('push'); pip.squash(6); pip.look(0, -.15); vtilt += 5; tell(words.holds);
    act_ = () => {}; stir();
  }
  const goal = () => keep({ x: end.x + TAIL.x * .4, y: end.y + TAIL.y * 1.12 + r * .86 });
  const head = () => ({ x: B.x - pip.M[0][1] * r * .35, y: B.y - r * (.92 + pip.flat) - B.up });
  function carry(d) {
    if (!held) return; t_ += d;
    yank *= Math.exp(-6.5 * d); const fade = Math.exp(-9 * d); tug.x *= fade; tug.y *= fade;
    const g = goal(), dx = g.x - B.x, dy = g.y - B.y, far = hyp(dx, dy) || 1, ux = dx / far, uy = dy / far, was = B.vx;
    if (stage === 'grip') {
      // It is heavy. He leans into it, it does not come, and then it does.
      const k = smooth(t_, 0, .3), lean = Math.sin(clamp((t_ - .1) / .42, 0, 1) * Math.PI) * 24, shake = t_ > .16 ? Math.sin(t_ * 88) * 1.3 * (t_ / .5) : 0;
      B.x = drag.x + ux * lean + shake; B.y = drag.y + uy * lean * .6; const h = head();
      hold(d, mix(start.x, h.x, k * .82) + tug.x, mix(start.y, h.y, k * .82) + tug.y, 460, 24); vtilt += (-(tilt - .2 + ux * .8 * k) * 200 - vtilt * 14) * d; tilt += vtilt * d;
      if (t_ > .54) { stage = 'haul'; t_ = 0; beat = 9; speed = clamp(far / 1.25, 210, 560); toWork(); pip.squash(5, 20); }
      return;
    }
    // In heaves: a small hop, a squash, a breath.
    const long = .4; beat += d; if (beat > long) { beat = 0; side = -side; burst++; pip.squash(3.4); pip.w[2] += side * 2.1 + ux * 1.2; }
    const k = beat / long, drive = k < .62 ? Math.sin(k / .62 * Math.PI) : 0, against = clamp(yank / limit(), 0, 1);
    const want = Math.min(speed * (.24 + 1.25 * drive), Math.sqrt(2 * 1500 * far) + 12) * (1 - against * .8);
    B.vx += (ux * want - B.vx) * 15 * d; B.vy += (uy * want - B.vy) * 15 * d; B.x += B.vx * d; B.y += B.vy * d; B.up = drive * r * .13 * smooth(far, 0, 60);
    const h = head(); hold(d, h.x + tug.x, h.y + tug.y, 950, 40);
    vtilt -= (B.vx - was) * .026; vtilt += (-(tilt - .24 + clamp(B.vx / 900, -.42, .42) - tug.x * .012) * 240 - vtilt * 11) * d; tilt = clamp(tilt + vtilt * d, -.85, 1.2);
    pip.look(ux * .55, uy * .3 - .1);
    if (far < 2.5 || t_ > 5) arrived();
  }
  function hold(d, x, y, k, c) { A.vx += ((x - A.x) * k - A.vx * c) * d; A.vy += ((y - A.y) * k - A.vy * c) * d; A.x += A.vx * d; A.y += A.vy * d; }
  const limit = () => clamp(W * .24, 130, 230);
  /// The mouse has no say, but he feels it. Pull hard and he lets go.
  function pull(dx, dy, d) {
    yank += d; tug.x += dx * .3; tug.y += dy * .3; const far = hyp(tug.x, tug.y), most = 26; if (far > most) { const s = (most + (far - most) * .15) / far; tug.x *= s; tug.y *= s; }
    pip.w[2] += clamp(dx * .035, -1, 1); vtilt += clamp(dx * .06, -2, 2); strainMore(dx, dy);
  }
  function strainMore(dx = 1, dy = 0) { if (yank > limit()) letGo(dx, dy); }
  function release() {
    held = false; lifted = 0; hand.busy = true; if (!mine) return hide(false);
    // Yours again, wherever your hand is by now. If it is outside, the drawn one waits a moment for it.
    loose = 280; hide(!real.in); if (!real.in) after(1.6, () => { if (mine && !held && !real.in) leave(); }, 'hand');
  }
  function letGo(dx, dy) {
    const d = hyp(dx, dy) || 1; release(); stage = 'free'; B.up = 0; tell(words.free); if (front === 'work') wear(running);
    P.x = clamp(P.x + tug.x, 0, W); P.y = clamp(P.y + tug.y, 0, H); vtilt += dx / d * 9;
    // It comes loose, and he sits down on it.
    let t = 0, vx = -dx / d * 330, vy = -dy / d * 200; pip.face('wow'); pip.squash(10); pip.w[2] -= dx / d * 5;
    act_ = s => { t += s; const e = Math.exp(-6 * s); vx *= e; vy *= e; const p = keep({ x: B.x + vx * s, y: B.y + vy * s }); B.x = p.x; B.y = p.y; if (t > .75) { act_ = null; homeward(); } }; stir();
  }
  function arrived() {
    release(); stage = 'tell'; B.up = 0; B.vx = B.vy = 0; pip.squash(6.5); pip.rock(side * .24); const y = B.y; let t = 0;
    act_ = d => { t += d; B.y = y + smooth(t, 0, .16) * 9; if (t > .16) act_ = null; }; speak();
  }
  /// A few words under him.
  let saying = 0;
  function speak() {
    drifts++; pip.face('happy'); pip.look(0, 0); wear(running);
    say.firstChild.textContent = words.titles[clamp(drifts, 1, words.titles.length) - 1]; say.lastChild.textContent = words.waits(from_);
    saying = 1; say.style.visibility = 'visible'; bubble(); say.w = say.offsetWidth; say.h = say.offsetHeight; bubble();
    anim(say, [{ opacity: 0, translate: '0 16px', scale: .9 }, { opacity: 1, offset: .35 }, { opacity: 1, translate: '0 0', scale: 1 }], 420, spring);
    after(.35, () => { tell(words.back); further(); }, 'pip'); after(1.8, homeward, 'pip');
  }
  function bubble() { if (!saying) return; const w = say.w || 200, h = say.h || 60, low = B.y + r + 15, under = low + h < H - 6; say.style.transform = `translate(${clamp(under ? B.x - w / 2 : B.x + r + 16, 10, W - w - 10)}px,${under ? low : B.y - h / 2}px)`; }
  function hideWords() { if (!saying) return; saying = 0; const a = anim(say, [{ opacity: 1 }, { opacity: 0, scale: .94 }], 130), end = () => { if (!saying) say.style.visibility = 'hidden'; }; if (a) a.onfinish = end; else end(); }

  function homeward() {
    if (stage === 'home' || stage === 'seat') return; forget('pip'); hideWords(); pip.face('happy'); B.up = 0;
    if (!mine && !touchOnly) after(.5, () => { if (!mine && !held && !glide && stage !== 'fetch') { shown(false); hand.busy = false; } }, 'hand');
    const done = () => { inside(); after(.8, settle, 'pip'); after(lonely ? .6 : 5, () => { if (front === 'work' && stage === 'home') tell(words.start); }, 'pip'); };
    if (still.matches) return done();
    stage = 'seat'; pip.look(0, 0);
    const foot = () => { const dx = B.x - home.x, dy = B.y - home.y, d = hyp(dx, dy) || 1, f = Math.min(d, 2.5 * r); return { x: home.x + dx / d * f, y: home.y + dy / d * f }; };
    const up = () => jump(() => home, r * 1.5, .46, () => { dip.v += 230; done(); }, hat ? 1 : 5.5);
    if (hyp(B.x - home.x, B.y - home.y) < 3.4 * r) return up();
    roll(foot, () => r * .9, 6.5, up);
  }
  /// The blocked page has a place for him, and there he gives it his flat look.
  function toPage() {
    if (stage === 'page' || holding()) return; const spot = $('.spot');
    const there = () => { stage = 'page'; B.up = 0; const s = middle(spot); B.x = s.x; B.y = s.y; pip.face('doubt'); pip.look(0, .1); if (!still.matches) pip.rock(.35); draw(); };
    if (stage === 'home') { B.x = home.x; B.y = home.y; outside(); }
    if (still.matches) return there();
    stage = 'going'; pip.face('doubt'); dip.v += 170; jump(() => middle(spot), r * 1.7, .62, there);
  }
  const stand = () => { if (stage === 'page') { Object.assign(B, middle($('.spot'))); draw(); } };
  reminder.addEventListener('input', () => { if (stage === 'page') { stand(); pip.look(clamp(reminder.selectionStart / 48 - 1, -.7, .7), .75); if (!pip.act && Math.random() < .25) pip.squash(2); } });
  reminder.addEventListener('focus', () => { touched(); if (stage === 'page') pip.look(0, .75); }); reminder.addEventListener('blur', () => { if (stage === 'page') pip.look(0, .1); });

  function body(d) {
    act_?.(d);
    dip.v += (-dip.y * 420 - dip.v * 17) * d; dip.y += dip.v * d; if (!act_ && Math.abs(dip.y) < .02 && Math.abs(dip.v) < .2) dip.y = dip.v = 0;
    if (wobble > 0) wobble = Math.max(0, wobble - d * 1.3);
  }

  // MARK: Coming and going

  function arrive() { here = true; if (on) { after(.9, settle, 'pip'); if (front === 'away' && !asked && !excused.has(where)) after(1, () => where === 'Instagram' ? toPage() : ask(where, 'touch')); } alone(); }
  /// Back on the timer at once, plain and still, because he is about to roll on.
  function rest() {
    here = false; forget(); if (held) release(); if (mine && !real.in || homing > 0) { mine = false; toy.classList.remove('mouse'); changed(); } glide = null; clear(); say.style.visibility = 'hidden'; saying = 0; act_ = null; dip.y = dip.v = 0; wobble = 0;
    if (front === 'away') { toWork(); raise(work); } inside(); pip.M = turning([0, 0, 0]); pip.w = [0, 0, 0]; pip.flat = pip.vflat = 0; pip.act = null; pip.up = 0; pip.gaze = [0, 0]; pip.look(0, 0); pip.face('happy');
    wear(running); tell(words.start); if (!mine) rest_pointer(); hand.busy = mine; draw();
  }
  /// Nobody touches it: it plays the first scene by itself, once.
  function alone() {
    if (played || !on || !here || still.matches) return;
    forget('idle'); const wait = d => after(d, () => { if (!here || played) return; if (moved < 3 || pipOut() || front !== 'work' || glide) return wait(2); played = lonely = true; line.setAttribute('aria-live', 'off'); if (!mine) Object.assign(P, end); visit(tiles.find(t => t.dataset.scene === 'video'), 'touch'); }, 'idle'); wait(3.4);
  }
  new IntersectionObserver(([e]) => {
    on = e.isIntersecting; toy.classList.toggle('on', on);
    if (on) { measure(); stir(); if (here) { alone(); after(.9, settle, 'pip'); } } else if (mine || homing > 0) { mine = false; toy.classList.remove('mouse'); changed(); }
  }, { threshold: .3 }).observe(toy);
  new ResizeObserver(measure).observe(toy); new ResizeObserver(() => { const b = toy.getBoundingClientRect(); left = b.left + scrollX; top = b.top + scrollY; }).observe(document.body);
  document.fonts?.ready.then(measure);
}

/// What only a picture needs: posts, things to buy, a game, the hour and the colours outside.
function furnish(el, page) {
  const $ = q => el.querySelector(q), day = page.world?.day;
  if (day?.length > 3) {
    const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), blend = (a, b, k) => a.map((v, i) => mix(v, b[i], k)), white = [255, 255, 255], deep = [38, 40, 92];
    const [front, water, edge, high] = day.map(rgb), far = [blend(edge, water, .42), blend(water, white, .12), blend(water, front, .55), front], set = (n, c) => $('.toy').style.setProperty('--' + n, `rgb(${c.map(Math.round).join()})`);
    if (high[0] * .3 + high[1] * .6 + high[2] * .1 < 110) $('.toy').classList.add('dusk');
    set('high', high); set('low', blend(edge, white, .25)); far.forEach((c, i) => { set('abcd'[i] + 0, blend(c, white, .38)); set('abcd'[i] + 1, blend(c, deep, .06 + i * .06)); });
  }
  $('.hour').textContent = new Date(2027, 0, 4, 12, 4).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' }); // it is noon on this part of the page
  for (const t of el.querySelectorAll('.tile[data-place]')) if (t.dataset.place) t.setAttribute('aria-label', `Open ${t.dataset.place}`);
  const colors = [['#bfe3ee', '#5fa9b8', '#2f7f93'], ['#f6d9b8', '#e0906a', '#b9604d'], ['#dccdf0', '#9a83c8', '#6b559c'], ['#cfe8c6', '#7fb98a', '#4b8a69']], post = ([p, q, r]) => `<div class="post" style="--p:${p};--q:${q};--r:${r}"><div><em></em><u></u><s></s></div></div>`;
  $('.strip').innerHTML = [...colors, ...colors].map(post).join('');
  const things = [
    ['#e3edf6', '<path d="M22 30h36v30a10 10 0 0 1-10 10H32a10 10 0 0 1-10-10z" fill="#5d8fd0"/><path d="M58 37h5a9 9 0 0 1 0 18h-5" fill="none" stroke="#5d8fd0" stroke-width="6"/><ellipse cx="40" cy="30" rx="18" ry="5" fill="#3c6bab"/>'],
    ['#f8e6d8', '<path d="M30 18h20l12 26H18z" fill="#e79a5c"/><rect x="37.5" y="44" width="5" height="24" fill="#8a5a44"/><rect x="26" y="66" width="28" height="6" rx="3" fill="#8a5a44"/>'],
    ['#e6f1e2', '<path d="M34 44C18 40 18 22 26 16c6 6 10 16 9 26 1-14 8-24 18-25 3 14-4 26-17 28z" fill="#5faa7c"/><path d="M26 48h28l-4 24H30z" fill="#c9785a"/>'],
    ['#f1e6f5', '<rect x="20" y="20" width="16" height="52" rx="3" fill="#9a7cc8"/><rect x="38" y="26" width="12" height="46" rx="3" fill="#e2a15f"/><path d="M53 30l11-3 9 43-11 2.5z" fill="#6fae9c"/>'],
    ['#fbeec9', '<circle cx="40" cy="45" r="25" fill="#eeb23f"/><path d="M40 20a25 25 0 0 0 0 50M16 40c14 8 34 8 48 0" fill="none" stroke="#c98620" stroke-width="3"/>'],
    ['#f6dfe1', '<path d="M14 58c0-12 6-14 10-24 8 6 14 2 16-1 6 12 18 14 24 16 4 2 4 9 2 13H16c-2 0-2-2-2-4z" fill="#d9707f"/><rect x="12" y="61" width="56" height="8" rx="4" fill="#fff"/>'],
  ];
  $('.shop').innerHTML = things.map(([c, d]) => `<i style="--p:${c}"><svg viewBox="0 0 80 88">${d}</svg></i>`).join('');
  const pawn = (x, y, dark, hop) => `<svg viewBox="0 0 40 40" class="${hop ? 'hop' : ''}" style="left:${x * 12.5}%;top:${y * 12.5}%"><g fill="${dark ? '#3d3558' : '#fffaf2'}" stroke="${dark ? '#2a2440' : '#8e80ab'}" stroke-width="1.5"><rect x="9" y="29" width="22" height="6" rx="3"/><path d="M16 17h8c0 5 2 8 4 12H12c2-4 4-7 4-12z"/><circle cx="20" cy="12.5" r="6"/></g></svg>`;
  $('.board').innerHTML = [[0, 1], [1, 1], [2, 2], [4, 1], [5, 3], [7, 1], [6, 1]].map(([x, y]) => pawn(x, y, true)).join('') + [[0, 6], [1, 5], [3, 6], [4, 4], [6, 6], [7, 6]].map(([x, y], i) => pawn(x, y, false, i === 2)).join('');
}
