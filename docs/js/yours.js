// Pip's things. He stands on a potter's wheel with presents round the rim. Turn it, and the one that comes to the front opens:
// two things spring out, you give him one, and the other goes into a present further on. The last one stays wrapped.
// Below that there is clay to colour him with. Beside it is his timer: pick a look, and he leaps over and kicks it round.
// Where there is no room beside, the timer comes below, and he rolls down onto it.
import { Ball, grab, clamp, mix, smooth, still, wake, turning, isHat } from './ball.js';
import { Clock, themes, always, weekly } from './clock.js';
import art from './art.js';

/// What the presents here hold, two at a time, and what each thing is called.
const pairs = [['flower', 'party'], ['glasses', 'bow'], ['scarf', 'straw']];
const names = { flower: 'a flower', party: 'a party hat', glasses: 'glasses', bow: 'a bow tie', scarf: 'a scarf', straw: 'a straw hat' };
/// The clay to pick from.
const clay = art.tones;

const wraps = ['sky', 'mint', 'sun', 'lilac', 'coral'], spots = ['neck', 'face', 'head'];
const beside = matchMedia('(min-width: 1000px)');                              // the same width as in yours.css
const FLAT = Math.sin(20 * Math.PI / 180), TALL = Math.cos(20 * Math.PI / 180), TRACK = .7; // the wheel is seen from 20 degrees up, and the presents stand this far out
const pic = (dir, n) => new URL(`../img/${dir}/${n}.webp`, import.meta.url).href;
/// One thing for the head, one for the face, one for the neck.
function spotOf(id) { if (clay.includes(id)) return 'clay'; if (isHat(id)) return 'head'; const at = art.wear[id], y = at ? at[1] + at[3] / 2 : 1; return y < -.3 ? 'head' : y < .4 ? 'face' : 'neck'; }

export default function (el, page) {
  const $ = s => el.querySelector(s);
  const make = (tag, name, to, more = {}) => { const e = document.createElement(tag); e.className = name; if (tag === 'img') { e.alt = ''; e.draggable = false; } if (tag === 'button') e.type = 'button'; Object.assign(e, more); to.append(e); return e; };
  looks(el, page, $, wheel(el, page, $, make));
}

// MARK: The wheel

function wheel(el, page, $, make) {
  const stage = $('.wheel'), hub = $('.hub'), seat = $('.wheel .seat'), stand = $('.stand'), ticks = $('.ticks'), range = $('.turn'), said = $('.wheel [role=status]'), word = $('.word'), tray = $('.tones');
  const pip = new Ball({ mood: 'happy', label: 'Pip' }); seat.append(pip.el);

  const sets = pairs.filter(p => p.every(id => art.wear[id])), many = Math.max(0, sets.length * 2 - 1), n = many + 1; // the last one stays shut
  const arc = 2 * Math.PI / n, end = n - .5;                                 // they stand evenly round the wheel
  let d = 200, r = 100, R = 400, B = 90, wide = 800;                          // Pip, half of him, half the wheel, a present, the room there is
  let q = 0, v = 0, held = null, go = null, open = 0, touched = false;        // q counts presents: the k-th is at the front when q is k + .5
  let dip = 0, vdip = 0, seen = false;

  // MARK: What is in which present

  /// The pairs come in order, and then the things that were left come round again.
  function inside(k) {
    const left = []; let two;
    for (let i = 0; i <= k; i++) { two = sets[i] || left.splice(0, 2); if (i < k) left.push(two[1 - (slots[i].pick ?? 0)]); }
    return two;
  }
  /// The present in which what is left at k comes round.
  const again = k => { const next = sets.length + Math.floor(k / 2); return next < many ? slots[next] : null; };

  const slots = [...Array(n)].map((_, k) => {
    const b = make('button', 'slot shut', hub, { tabIndex: -1 }), kind = k === many ? 'white' : wraps[k % wraps.length]; b.setAttribute('aria-label', 'A present');
    make('i', 'dent', b); const box = make('img', 'box', b, { src: pic('yours', 'box-' + kind) }), lid = make('img', 'lid', b, { src: pic('yours', 'lid-' + kind) });
    const t = { k, el: b, box, lid, shut: true, pick: null, two: null, past: false, want: 1, full: 1, vfull: 0, off: 0, lift: 0, up: 0, vup: 0, lean: 0, vlean: 0, x: 0, y: 0, f: 1, z: 0 };
    b.addEventListener('click', () => { if (stage.moved) return; if (t.shut) { if (k === many && Math.abs(q - end) < .1) tease(true); else travel(k + .5); } else if (t.pick !== null && on[spotOf(t.two[t.pick])] === t.two[t.pick]) put(spotOf(t.two[t.pick]), null); });
    return t;
  });

  // MARK: Everything that can be on him, on the wheel or in the air

  const sprites = {}, on = {}, want = {}, base = {}, tones = {};
  function sprite(id) {
    if (sprites[id]) return sprites[id];
    const b = make('button', 'thing', hub, { tabIndex: -1 }), spot = spotOf(id), lump = spot === 'clay', [x, y, w, h] = lump ? [-1, -1, 2, 2] : art.wear[id];
    make('img', '', b, { src: pic('pip', (lump ? 'body-' : 'wear-') + id) });
    const s = sprites[id] = { id, el: b, spot, w, h, ox: lump ? 0 : x + w / 2, oy: lump ? -.6 : y + h / 2, mode: 'none', x: 0, y: 0, s: 1, a: 0, o: 1, home: null, side: 0, z: -1 };
    b.style.width = `${w * r}px`; b.style.height = `${h * r}px`;
    b.addEventListener('click', () => { if (stage.moved || b.moved) return; if (s.mode === 'offer') choose(s.home, s.side); else if (s.mode === 'plate') put(spot, id); });
    b.addEventListener('pointerenter', () => { if (s.mode === 'offer' && !pip.move) { clearInterval(glance); pip.look(...toward(s)); pip.face('wow'); } });
    b.addEventListener('pointerleave', () => { if (s.mode === 'offer' && !pip.move) { pip.face('happy'); glances(s.home); } });
    b.addEventListener('focus', () => { if (s.mode === 'offer') { clearInterval(glance); pip.look(...toward(s)); } });
    carry(s); return s;
  }
  function mode(s, m) {
    s.mode = m; s.el.className = `thing ${m}${s.side ? ' b' : ''}`; s.el.style.visibility = m === 'none' || m === 'on' ? 'hidden' : 'visible';
    s.el.tabIndex = m === 'offer' || m === 'plate' ? 0 : -1; if (m === 'offer' || m === 'plate') s.el.setAttribute('aria-label', `${m === 'offer' ? 'Give Pip' : 'Put on'} ${names[s.id]}`);
  }
  const him = () => ({ x: pip.x, y: pip.y - TALL * r - pip.up * 2 * r });
  const fit = (s, w, h, most) => Math.min(w / (s.w * r), h / (s.h * r), most);
  /// Where something is, or is going to: its middle, its size and how much of it can be seen.
  function place(s, to) {
    const t = to.slot;
    if (to.on === 'pip') { const p = him(); return { x: p.x + s.ox * r, y: p.y + s.oy * r, s: s.spot === 'clay' ? .34 : 1, o: 1 }; }
    if (to.on === 'offer') { const x = Math.min(d * 1.04, wide / 2 - d * .36); return { x: s.side ? x : -x, y: -d * 1.02, s: fit(s, d * .8, d * .6, 1.3), o: 1 }; }
    if (to.on === 'plate') { const k = fit(s, B * .95, B * .72, .85) * t.f; return { x: t.x, y: t.y - t.up - s.h * r * k * .47, s: k, o: 1 }; }
    if (to.on === 'box') return { x: t.x, y: t.y - B * .34 * t.f, s: fit(s, B * .5, B * .5, .6) * t.f, o: 1 };
    if (to.on === 'dish') { const b = tones[s.id].getBoundingClientRect(), h = hub.getBoundingClientRect(); return { x: b.x + b.width / 2 - h.x, y: b.y + b.height * .42 - h.y, s: b.width * .62 / d, o: 1 }; }
    return { x: to.x, y: to.y, s: .5, o: 0 };                                  // off into the air
  }
  const live = () => seen && !pip.hidden && !document.hidden;
  /// Throws it there in an arc. `from` is where it starts if it isn't anywhere yet.
  function send(s, to, { from, high = .55, long = .56, flip = 0 } = {}) {
    if (s.mode === 'on') Object.assign(s, place(s, { on: 'pip' }), { a: 0 }); else if (s.mode === 'none') Object.assign(s, place(s, from || { on: 'air', x: s.ox * r, y: -d * 2.3 }), { a: 0 });
    s.to = to; if (still.matches || !live()) { Object.assign(s, place(s, to), { a: 0 }); return arrive(s); }
    s.fly = { t: 0, long: long * clamp(1 - (Math.abs(v) - 1.5) * .09, .5, 1), x: s.x, y: s.y, s: s.s, o: s.o, a: s.a, high: high * d, flip }; mode(s, 'fly'); turn();
  }
  function arrive(s) {
    const to = s.to; s.fly = null; s.a = 0;
    if (to.on === 'pip') return land(s);
    if (to.on === 'plate') { mode(s, 'plate'); s.at = to.slot; bounce(to.slot, .5); }
    else if (to.on === 'offer') mode(s, 'offer');
    else { mode(s, 'none'); if (to.on === 'box') { to.slot.lift = 0; bounce(to.slot, .8); } }
    colors(); turn();
  }
  const bounce = (t, much) => { if (!still.matches) { t.vup += much * d * 1.6; turn(); } };

  // MARK: Dressing him

  function dress() { page.dressed({ tone: on.clay || clay[0], wear: spots.map(p => on[p]).filter(Boolean) }, false); }
  /// What he should have on that spot. It flies there, and what was there makes room when it lands.
  function put(spot, id) {
    home(); want[spot] = id || null;
    if (!id) { const old = on[spot]; if (old) { on[spot] = null; goHome(sprite(old)); dress(); } return worn(); }
    if (on[spot] === id) return worn();
    const s = sprite(id), hat = spot === 'head';
    send(s, { on: 'pip' }, { from: tones[id] && { on: 'dish' }, high: hat ? .4 : .34, long: hat ? .54 : .5, flip: hat ? 360 : 0 }); if (s.fly) watch(s); worn();
  }
  function land(s) {
    const { spot, id } = s, old = on[spot]; if (want[spot] !== id) return goHome(s);
    on[spot] = id; mode(s, 'on'); if (spot === 'clay') { if (old && sprites[old]) mode(sprites[old], 'none'); spill(id); } else { dress(); if (old && old !== id) goHome(sprite(old), true); }
    worn(); if (still.matches && !pip.move) { pip.look(0, 0); pip.face('happy'); } if (!live() || still.matches) return;
    const heavy = { head: 8, clay: 7 }[spot] || 5;
    pip.squash(heavy, spot === 'face' ? 0 : 90); if (spot === 'head') { pip.hat.up = .01; pip.hat.v = 2.6; } else pip.w[0] += spot === 'face' ? -2.5 : 1.5;
    vdip += heavy * 17; slots.forEach(t => bounce(t, .14 + .1 * Math.random())); if (!pip.move) pip.face('cheer'); admire(spot);
  }
  /// Off him, and back to its place on the wheel. What the time of year put on him just flies off.
  function goHome(s, off) {
    const t = s.home; if (off || s.mode !== 'fly') s.mode = 'on';
    if (t && !t.shut && t.pick !== null) send(s, { on: 'plate', slot: t }, { high: .75 });
    else if (s.spot === 'clay') send(s, { on: 'dish' }); else send(s, { on: 'air', x: s.ox * r + d * 1.2, y: -d * 1.4 }, { high: .5, flip: 200, long: .7 });
  }
  /// What was on that spot before the k-th present.
  function before(spot, k) { for (let i = k - 1; i >= 0; i--) if (slots[i].pick !== null && !slots[i].shut) { const id = slots[i].two[slots[i].pick]; if (spotOf(id) === spot) return id; } return base[spot] || null; }
  function worn() { for (const t of slots) { const id = t.pick !== null ? t.two[t.pick] : null, w = !!id && on[spotOf(id)] === id; t.el.classList.toggle('worn', w); t.el.tabIndex = w ? 0 : -1; t.el.setAttribute('aria-label', w ? `Take off ${names[id].replace('a ', 'the ')}` : 'A present'); } colors(); }

  /// The new colour starts where the clay hit him and runs over the rest.
  let wash = null;
  function spill(id) {
    wash?.end(); if (still.matches || !live()) return dress();
    const e = document.createElement('div'), drop = make('i', '', e), img = make('img', '', drop, { src: pic('pip', 'body-' + id) }); e.className = 'wash'; let t = 0;
    const draw = () => { const k = mix(.12, 2.3, smooth(t)), y = -r * .8 * (1 - smooth(t, .3, 1)); drop.style.transform = `translateY(${y}px) scale(${k})`; img.style.transform = `scale(${1 / k}) translateY(${-y}px)`; };
    const me = wash = { end() { if (wash !== me) return; wash = null; dress(); setTimeout(() => e.remove(), 60); }, step(dt) { if (wash !== me) return false; t += dt / .42; if (t >= 1) { me.end(); return false; } draw(); } };
    draw(); pip.body.after(e); wake(me);
  }

  // MARK: Where he looks

  let glance = 0, vain = 0, watched = null;
  function toward(s) { const p = him(); return [clamp((s.x - p.x) / d * .8, -1, 1), clamp((s.y - p.y) / d * .8, -1, 1)]; }
  function watch(s) { clearInterval(glance); clearTimeout(vain); if (!pip.move) { pip.face('wow'); pip.look(...toward(s)); } watched = s; }
  /// From one to the other, until you give him one.
  function glances(t) {
    clearInterval(glance); clearTimeout(vain); if (still.matches) return; let i = 0;
    const look = () => { if (t.shut || t.pick !== null || !live()) return clearInterval(glance); if (pip.move) return; const s = sprite(t.two[i++ % 2]); pip.look(s.side ? .85 : -.85, -.3); if (i > 1) pip.face('happy'); };
    glance = setInterval(look, 1000); setTimeout(look, 380);
  }
  /// He has a good look at himself.
  function admire(spot) {
    clearInterval(glance); clearTimeout(vain); const look = { head: [[0, -1], [-.8, -.45], [.8, -.45]], face: [[-.9, 0], [.9, 0]], neck: [[0, 1], [-.7, .5], [.7, .5]] }[spot] || [[-.9, .3], [.9, .3]]; let i = 0;
    vain = setTimeout(function next() { if (pip.move || !live()) return; if (i < look.length) { pip.face('happy'); pip.look(...look[i++]); vain = setTimeout(next, 430); } else { pip.look(0, 0); const t = slots[open - 1]; if (t && t.pick === null) glances(t); } }, 520);
  }

  // MARK: Over to his timer and back

  let away = null, stay = 0, size = 1;                                       // away: { land } while he is on his way there, {} while he stands on it
  function grow(k) { size = k; pip.el.style.scale = k === 1 ? '' : k; }
  /// One jump in an arc, looking where he goes.
  function leap(to, high, long, done) {
    const a = { x: pip.x, y: pip.y, s: size }, side = Math.sign(to.x - a.x) || 1; pip.busy = true; pip.up = 0; seat.classList.add('out', 'away'); pip.face('wow'); pip.squash(7);
    pip.act = { t: 0, long, do(k) {
      pip.goal = k < .55 ? [side, -.5] : [side * .3, .9]; pip.M = turning([-pip.gaze[1] * .42, pip.gaze[0] * .55, side * .32 * Math.sin(2 * Math.PI * k)]);
      pip.x = mix(a.x, to.x, k); pip.y = mix(a.y, to.y, k) - high * 4 * k * (1 - k); grow(mix(a.s, to.s, smooth(k)));
    }, end() { pip.busy = false; pip.w = [0, 0, side * 2]; done(); } }; wake(pip);
  }
  /// Goes to where `to` says and calls `land` when he comes down, or at once if he stands there. Says no if he can't.
  function visit(to, land) {
    if (!live() || pip.move || still.matches) return false; clearTimeout(stay); clearInterval(glance); clearTimeout(vain); clearTimeout(invited);
    if (away?.land) return true; if (away) { land(); soon(); return true; }
    away = { land }; leap(to(), d * .42, .38, () => { away = {}; pip.squash(9); land(); soon(); }); return true;
  }
  const soon = () => { stay = setTimeout(home, 1500); };
  /// Back onto the wheel. Whatever he was about to do over there happens without him.
  function home() {
    clearTimeout(stay); if (!away || away.back) return; const { land } = away; away = { back: true }; pip.act = null; pip.busy = false; land?.();
    leap({ x: 0, y: 0, s: 1 }, d * .7, .38, () => { settle(); pip.face('cheer'); vdip += 130; pip.squash(8); slots.forEach(t => bounce(t, .2 + .1 * Math.random())); turn(); vain = setTimeout(() => { if (pip.move || !live()) return; pip.face('happy'); pip.look(0, 0); const t = slots[open - 1]; if (t && t.pick === null) glances(t); }, 620); });
  }
  function settle() { away = null; grow(1); seat.classList.remove('out', 'away'); }
  /// He looks over there while you choose.
  function peer(on) { if (away || pip.move || still.matches || !live()) return; clearInterval(glance); clearTimeout(vain); if (on) pip.look(1, .1); else { pip.look(0, 0); const t = slots[open - 1]; if (t && t.pick === null) glances(t); } }

  // MARK: Presents

  const list = t => t.two.map(id => names[id]).join(' or ');
  function unwrap(t) {
    t.shut = false; t.past = false; t.pick = null; t.want = 1; t.two = inside(t.k); t.el.classList.remove('shut'); bounce(t, .7); vdip += 60;
    t.two.forEach((id, i) => { const s = sprite(id); s.home = t; s.side = i; s.fly = null; mode(s, 'none'); send(s, { on: 'offer' }, { from: { on: 'box', slot: t }, high: .5, long: .5 }); });
    if (!pip.move) pip.face('wow'); glances(t); said.textContent = `A present. Pick ${list(t)}.`;
  }
  /// You give him one. The other goes into a present further round.
  function choose(t, i) {
    if (t.shut || t.pick !== null) return; if (t.two.some(id => sprite(id).el === document.activeElement)) range.focus({ preventScroll: true }); t.pick = i; t.want = 0; t.el.classList.add('empty'); clearInterval(glance);
    const s = sprite(t.two[i]), other = sprite(t.two[1 - i]), next = again(t.k);
    if (next) { other.home = next; send(other, { on: 'box', slot: next }, { high: .75, long: .74 }); if (!still.matches && live()) next.lift = .5; }
    else send(other, { on: 'air', x: (other.side ? 1 : -1) * d * 1.9, y: -d * .9 }, { high: .6, long: .7, flip: 160 });
    put(s.spot, s.id); talk(); said.textContent = `Pip has ${names[s.id]} on.`;
  }
  /// Back to before you chose.
  function undo(t) {
    if (t.pick === null) return; const s = sprite(t.two[t.pick]), { spot, id } = s; t.pick = null; t.past = false;
    if (want[spot] !== id && on[spot] !== id) return; const old = before(spot, t.k); want[spot] = old;
    if (on[spot] === id) { on[spot] = null; mode(s, 'on'); Object.assign(s, place(s, { on: 'pip' })); dress(); }
    if (old) put(spot, old);
  }
  function rethink(t) { const from = again(t.k); undo(t); t.want = 1; t.el.classList.remove('empty'); t.two.forEach((id, i) => { const s = sprite(id); s.home = t; s.side = i; send(s, { on: 'offer' }, { from: from ? { on: 'box', slot: from } : undefined, high: .3, long: .45 }); }); worn(); glances(t); }
  function wrap(t) {
    undo(t); t.shut = true; t.want = 1; t.lift = .5; t.el.classList.add('shut'); t.el.classList.remove('empty'); let any = false; clearInterval(glance);
    t.two.forEach(id => { const s = sprite(id); if (s.home === t && s.mode !== 'none') { any = true; send(s, { on: 'box', slot: t }, { high: .4, long: .42 }); } }); if (!any) t.lift = 0;
    worn(); if (!pip.move) { pip.look(0, .3); pip.face('happy'); }
  }
  /// Turned past without giving him anything: what was in it goes back.
  const leave = t => { if (t && !t.shut && t.pick === null) wrap(t); };
  /// The last one stays shut. Something in it would like to get out.
  let teasing = 0;
  function tease(more) {
    clearTimeout(teasing); if (still.matches) return; const t = slots[many]; if (!live() || Math.abs(q - end) > .3) return;
    clearTimeout(vain); clearInterval(glance); t.vlean += (Math.random() < .5 ? -1 : 1) * (more ? 11 : 7); if (more) bounce(t, .8); setTimeout(() => { t.vlean *= -1.3; bounce(t, .35); }, 210);
    if (!pip.move) { pip.face('wow'); pip.look(0, 1); setTimeout(() => { if (!pip.move && live()) { pip.face('happy'); pip.look(0, 0); } }, 1300); } turn();
    teasing = setTimeout(tease, 2600);
  }
  function talk() { const t = slots[open - 1], now = q > end - .4 ? 'keep' : t && !t.shut && t.pick === null ? 'pick' : 'turn'; if (word.now === now) return; word.now = now; word.classList.add('out'); setTimeout(() => { word.textContent = word.dataset[word.now]; word.classList.remove('out'); }, still.matches ? 0 : 160); }

  // MARK: Turning

  const near = q => q < .25 ? 0 : clamp(Math.round(q - .5) + .5, .5, end);
  const jump = to => { q = to; v = 0; go = null; draw(0); };
  /// Quicker and quicker, and then it is there.
  function travel(to) { touched = true; home(); to = clamp(to, 0, end); if (still.matches) return jump(to); const far = Math.abs(to - q); go = far < .9 ? { spring: to } : { from: q, to, t: 0, long: .5 + .42 * far ** .85 }; turn(); }
  /// Let go of, it runs on and comes to rest with a present at the front.
  function release() {
    const t = slots[open - 1], wait = t && !t.shut && t.pick === null && Math.abs(v) < 4.5, to = wait ? t.k + .5 : near(clamp(q + clamp(v, -14, 14) * (Math.abs(v) < 4.5 ? .25 : .9), Math.floor(q) - .5, Math.floor(q) + 1.5)); if (still.matches) return jump(near(q));
    go = Math.abs(to - q) > .7 && Math.sign(to - q) === Math.sign(v) ? { glide: to, from: q, t: 0, tau: clamp(Math.abs((to - q) / v), .25, 1.1) } : { spring: to }; turn();
  }

  const me = { step }; function turn() { wake(me); }
  function step(dt) {
    if (!dt) return; const was = q, before = v;
    if (held) { q += (held.q - q) * (1 - Math.exp(-dt * 34)); v = mix(v, (q - was) / dt, .3); }
    else if (go && 'spring' in go) { for (let i = 0; i < 4; i++) { v += ((go.spring - q) * 130 - v * 17) * dt / 4; q += v * dt / 4; } if (Math.abs(v) < .01 && Math.abs(go.spring - q) < .001) { q = go.spring; v = 0; go = null; } }
    else if (go && 'glide' in go) { go.t += dt; q = go.glide - (go.glide - go.from) * Math.exp(-go.t / go.tau); v = (q - was) / dt; if (Math.abs(go.glide - q) < .06) go = { spring: go.glide }; }
    else if (go) { go.t += dt; const u = Math.min(go.t / go.long, 1), e = u < .86 ? u * u / .86 : 1 - (1 - u) ** 2 / .14; q = mix(go.from, go.to, e); v = (q - was) / dt; if (u >= 1) go = { spring: go.to }; }
    else v = 0;
    // He feels it when the wheel starts and stops.
    const jolt = clamp(v - before, -1.2, 1.2); if (!still.matches && !pip.hidden && Math.abs(jolt) > .02) { pip.w[1] -= jolt * .5; pip.w[2] -= jolt * .28; wake(pip); }
    return draw(dt) || held || go ? undefined : false;
  }
  function draw(dt) {
    let busy = false, t = slots[open - 1];
    // What has come to the front, and what has left it.
    while (open < many && q >= open + .5 - .03) { leave(t); t = slots[open++]; }
    while (open && q < open - .5 - .16) { if (!t.shut) wrap(t); t = slots[--open - 1]; }
    if (t && q > open + .02) { leave(t); if (t.pick !== null) t.past = true; } else if (t?.past && q < open - .12) rethink(t);
    if (t?.shut && Math.abs(q - open + .5) < .45 && Math.abs(v) < 4) unwrap(t);
    if (Math.abs(q - end) < .1) { if (!draw.end) { draw.end = true; said.textContent = word.dataset.keep; teasing = setTimeout(tease, 350); } } else if (draw.end && q < end - .3) { draw.end = false; clearTimeout(teasing); }
    const now = near(q) ? Math.round(near(q) + .5) : 0, at = slots[now - 1], text = !now ? word.dataset.turn : now === n ? word.dataset.keep : at.two && !at.shut ? list(at) : 'A present'; if (now !== draw.now) range.value = draw.now = now; if (text !== draw.text) range.setAttribute('aria-valuetext', draw.text = text); talk();

    vdip += (-dip * 420 - vdip * 17) * dt; dip += vdip * dt; if (Math.abs(dip) + Math.abs(vdip) > .05) busy = true; else dip = vdip = 0; // it gives a little when something lands
    hub.style.transform = dip ? `translateY(${dip.toFixed(2)}px)` : 'none';
    ticks.style.transform = `scaleY(${FLAT}) rotate(${(q * arc * 180 / Math.PI).toFixed(3)}deg)`;
    for (const t of slots) {
      const f = (t.k + .5 - q) * arc, c = Math.cos(f), quick = still.matches; t.x = Math.sin(f) * R * TRACK; t.y = c * R * TRACK * FLAT + R * .028; t.f = mix(.8, 1.08, (c + 1) / 2);
      if (t.up || t.vup) { t.vup -= d * 11 * dt; t.up += t.vup * dt; if (t.up <= 0) { t.up = 0; t.vup = t.vup < -d * .5 ? t.vup * -.32 : 0; } busy = true; }
      if (t.lean || t.vlean) { t.vlean += (-t.lean * 330 - t.vlean * 9) * dt; t.lean += t.vlean * dt; if (Math.abs(t.lean) + Math.abs(t.vlean) < .003) t.lean = t.vlean = 0; busy = true; }
      t.vfull += ((t.want - t.full) * 260 - t.vfull * 20) * dt; t.full += t.vfull * dt; if (quick || Math.abs(t.want - t.full) + Math.abs(t.vfull) < .004) { t.full = t.want; t.vfull = 0; } else busy = true;
      const lid = t.shut ? t.lift : 1; if (t.off !== lid) { t.off = quick ? lid : lid > t.off ? Math.min(lid, t.off + dt * 2.4) : Math.max(lid, t.off - dt * 3.4); busy = true; }
      const full = Math.max(0, t.full), o = t.off, z = 40 + Math.round(c * 30) + (c >= 0 ? 1 : -1), lean = t.lean ? ` rotate(${t.lean.toFixed(4)}rad)` : '';
      t.el.style.transform = `translate(${t.x.toFixed(2)}px,${t.y.toFixed(2)}px) scale(${t.f.toFixed(4)})`;
      t.box.style.transform = `translateY(${-t.up}px)${lean} scale(${mix(.5, 1, full)},${full})`; t.box.style.opacity = full > .03 ? 1 : 0;
      t.lid.style.transform = `translate(${B * 1.05 * o}px,${-t.up - B * (2.6 * o - 2.1 * o * o) - Math.abs(t.lean) * B * .5}px)${lean} rotate(${64 * o}deg)`; t.lid.style.opacity = t.shut ? full > .5 ? 1 : 0 : 1 - smooth(o, .5, .95);
      if (z !== t.z) t.el.style.zIndex = t.z = z;
    }
    for (const id in sprites) if (move(sprites[id], dt)) busy = true;
    return busy;
  }
  /// Puts one thing where it is now.
  function move(s, dt) {
    if (s.mode === 'none' || s.mode === 'on') return false; let busy = false, z = 95;
    if (s.mode === 'fly') {
      const f = s.fly; f.t += dt / f.long; const k = Math.min(f.t, 1), to = place(s, s.to), e = mix(k, k * k * (3 - 2 * k), .35), air = 4 * k * (1 - k);
      s.x = mix(f.x, to.x, e); s.y = mix(f.y, to.y, k) - f.high * air; s.s = mix(f.s, to.s, e) * (1 + .22 * air); s.a = mix(f.a, 0, e) + f.flip * (f.flip % 360 ? k : smooth(k, 0, .9)); s.o = mix(f.o, to.o, k * k);
      if (watched === s && !pip.move) pip.look(...toward(s));
      if (s.to.slot && k > .5 && s.to.slot.y < 0) z = s.to.slot.z - 1;
      if (f.t >= 1) { if (watched === s) watched = null; arrive(s); if (s.mode === 'on' || s.mode === 'none') return true; } busy = true;
    }
    if (s.mode === 'plate') { Object.assign(s, place(s, { on: 'plate', slot: s.at }), { a: 0 }); z = s.at.z; }
    if (s.mode === 'offer') { const to = s.drag || place(s, { on: 'offer' }), k = still.matches || !dt ? 1 : 1 - Math.exp(-dt * (s.drag ? 26 : 14)); s.x += (to.x - s.x) * k; s.y += (to.y - s.y) * k; if (s.drag) { pip.look(...toward(s)); busy = true; } else { s.s = to.s; s.o = 1; if (Math.hypot(to.x - s.x, to.y - s.y) > .3) busy = true; } }
    s.el.style.transform = `translate(${s.x.toFixed(2)}px,${s.y.toFixed(2)}px) rotate(${s.a.toFixed(2)}deg) scale(${s.s.toFixed(4)}) translate(${-s.w * r / 2}px,${-s.h * r / 2}px)`; s.el.style.opacity = s.o;
    if (z !== s.z) s.el.style.zIndex = s.z = z; return busy;
  }

  // MARK: Hands

  const per = () => Math.min(R * .85 * arc, 330) / 1.15;                      // how many pixels bring the next present
  stage.addEventListener('pointerdown', e => { stage.moved = false; if (e.button || e.target.closest('.ball')) return; home(); if (e.target.closest('.offer')) return; stage.down = { id: e.pointerId, x: e.clientX, q, on: false }; });
  addEventListener('pointermove', e => {
    const g = stage.down; if (!g || g.id !== e.pointerId) return;
    if (!g.on) { if (Math.abs(e.clientX - g.x) < 5) return; g.on = true; g.x = e.clientX; g.q = q; go = null; touched = stage.moved = true; stage.setPointerCapture(g.id); stage.classList.add('held'); held = { q }; return; }
    let to = g.q - (e.clientX - g.x) / per(); if (to < 0) to *= .25; if (to > end) to = end + (to - end) * .25; held.q = to; if (still.matches) { q = clamp(to, 0, end); draw(0); } else turn();
  });
  const drop = e => { const g = stage.down; if (!g || g.id !== e.pointerId) return; stage.down = null; if (!g.on) return; stage.classList.remove('held'); held = null; release(); setTimeout(() => { stage.moved = false; }, 0); };
  addEventListener('pointerup', drop); addEventListener('pointercancel', drop);
  // Two fingers sideways on a trackpad turn it too.
  let calm = 0;
  stage.addEventListener('wheel', e => { if (Math.abs(e.deltaX) <= Math.abs(e.deltaY)) return; e.preventDefault(); touched = true; go = null; held ||= { q }; held.q = clamp(held.q + e.deltaX / per(), -.08, end + .08); if (still.matches) q = held.q; turn(); clearTimeout(calm); calm = setTimeout(() => { held = null; v = clamp(v, -2, 2); release(); }, 110); }, { passive: false });
  range.max = n; range.addEventListener('input', () => travel(+range.value ? range.value - .5 : 0));
  /// Pick a thing up and put it on him.
  function carry(s) {
    const b = s.el; let g = null;
    b.addEventListener('pointerdown', e => { b.moved = false; if (e.button || s.mode !== 'offer') return; b.setPointerCapture(e.pointerId); g = { id: e.pointerId, x: e.clientX - s.x, y: e.clientY - s.y, x0: e.clientX, y0: e.clientY }; });
    b.addEventListener('pointermove', e => { if (!g || g.id !== e.pointerId || s.mode !== 'offer') return; if (!b.moved && Math.hypot(e.clientX - g.x0, e.clientY - g.y0) < 6) return; b.moved = true; clearInterval(glance); s.drag = { x: e.clientX - g.x, y: e.clientY - g.y }; turn(); });
    const up = e => { if (!g || g.id !== e.pointerId) return; g = null; const at = s.drag; s.drag = null; if (!at || s.mode !== 'offer') return; const p = him(), home = place(s, { on: 'offer' }); if (e.type === 'pointerup' && Math.hypot(at.x - p.x, at.y - p.y + r * .3) < r * 1.7 && Math.hypot(at.x - home.x, at.y - home.y) > r * .4) choose(s.home, s.side); else { glances(s.home); turn(); } };
    b.addEventListener('pointerup', up); b.addEventListener('pointercancel', up);
  }
  grab(pip, {
    area: () => { const b = stage.getBoundingClientRect(), s = el.getBoundingClientRect(); return { left: 0, right: document.documentElement.clientWidth, top: Math.max(s.top, b.top - d * .6), bottom: b.bottom }; }, mood: () => 'happy',
    tapped: () => { clearTimeout(vain); pip.look(0, 0); },
    // He rolls right over the wheel, and what stands there jumps out of his way.
    moved: p => { if (away) { clearTimeout(stay); settle(); } seat.classList.toggle('out', Math.hypot(p.x, p.y) > d * .12); const at = him(); for (const t of slots) if (!t.up && Math.abs(t.x - at.x) < r && Math.abs(t.y - at.y - r) < r * .7) bounce(t, clamp(Math.hypot(p.vx, p.vy) / 900, .3, 1)); },
  });

  // MARK: Clay

  for (const id of clay) {
    const b = tones[id] = make('button', 'tone', tray); b.setAttribute('role', 'radio'); b.setAttribute('aria-label', id[0].toUpperCase() + id.slice(1));
    make('img', 'dish', b, { src: pic('yours', 'dish') }); make('img', 'clay', b, { src: pic('pip', 'body-' + id) }); b.addEventListener('click', () => put('clay', id));
  }
  tray.addEventListener('keydown', e => { const by = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key]; if (!by) return; e.preventDefault(); const next = tones[clay[(clay.indexOf(want.clay) + by + clay.length) % clay.length]]; next.focus(); next.click(); });
  /// The one he is made of is not in its dish.
  function colors() { for (const id in tones) { const mine = id === want.clay; tones[id].classList.toggle('gone', mine || sprites[id]?.mode === 'fly'); tones[id].setAttribute('aria-checked', mine); tones[id].tabIndex = mine || !tones[want.clay] && id === clay[0] ? 0 : -1; } }

  // MARK: Coming and going

  function measure() {
    d = seat.offsetWidth; r = d / 2; R = stand.offsetWidth / 2.06; wide = stage.clientWidth; B = Math.min(R * .3, R * TRACK * arc * .92, d * .62); hub.style.setProperty('--b', `${B * 1.38}px`);
    for (const id in sprites) { const s = sprites[id]; s.el.style.width = `${s.w * r}px`; s.el.style.height = `${s.h * r}px`; } draw(0);
  }
  /// He may have changed somewhere else on the page.
  function sync() {
    const o = page.outfit();
    for (const spot of [...spots, 'clay']) {
      const id = spot === 'clay' ? o.tone : o.wear.find(w => spotOf(w) === spot) || null, old = on[spot]; want[spot] = id; if (id === old) continue; on[spot] = id;
      if (old && sprites[old]?.mode === 'on') { const s = sprites[old], t = s.home; s.at = t; mode(s, t && !t.shut && t.pick !== null ? 'plate' : 'none'); }
      if (id && sprites[id]?.mode === 'plate') mode(sprites[id], 'on');
      if (!slots.some(t => t.pick !== null && t.two[t.pick] === id)) base[spot] = id;
    }
    worn(); turn();
  }
  let invited = 0;
  /// Until someone has turned it, it stirs now and then.
  function invite() { clearTimeout(invited); if (touched || still.matches) return; invited = setTimeout(() => { if (touched || !live()) return; v = 1.9; go = { spring: 0 }; bounce(slots[0], .8); if (!pip.move) { pip.look(.55, .45); setTimeout(() => !touched && live() && !pip.move && pip.look(0, 0), 1100); } turn(); invite(); }, 2600); }
  page.seat(seat, pip, {
    high: .12,
    arrive() { sync(); pip.face('happy'); if (!still.matches) { vdip += 120; pip.squash(5); } invite(); const t = slots[open - 1]; if (t && t.pick === null) glances(t); if (draw.end) teasing = setTimeout(tease, 900); },
    leave() { clearInterval(glance); clearTimeout(vain); clearTimeout(invited); clearTimeout(teasing); },
    rest() { for (const id in sprites) { const s = sprites[id]; if (s.mode === 'fly' && s.to.on === 'pip') { Object.assign(s, place(s, s.to)); arrive(s); } } wash?.end(); clearTimeout(vain); clearTimeout(stay); pip.act = null; pip.busy = false; if (away) { const { land } = away; settle(); land?.(true); } pip.up = 0; pip.x = pip.y = pip.vx = pip.vy = 0; pip.move = null; pip.rides = false; seat.classList.remove('out'); pip.look(0, 0); pip.face('happy'); },
  });
  new IntersectionObserver(([e]) => { seen = e.isIntersecting; if (seen) turn(); }).observe(stage);
  ticks.innerHTML = [...Array(n * 20)].map((_, i) => { const f = i / n / 10 * Math.PI, big = i % 20 === 10; return `<circle cx="${(Math.sin(f) * 97.5).toFixed(2)}" cy="${(Math.cos(f) * 97.5).toFixed(2)}" r="${big ? 1.15 : .55}"/>`; }).join('');
  new ResizeObserver(measure).observe(stage); measure(); sync();
  return { pip, hub, visit, peer, size: () => d, at: () => { const b = seat.getBoundingClientRect(); return { x: b.x + b.width / 2, y: b.y + b.height / 2 }; } };
}

// MARK: His timer

function looks(el, page, $, over) {
  const rack = $('.rack'), seat = $('.rack .seat'), deck = $('.deck'), tile = $('.tile'), fan = $('.fan'), two = $('.two'), called = $('.called'), week = weekly(page.today), clock = new Clock({ theme: always[0], text: '25 min', part: .73 });
  const pip = new Ball({ mood: 'happy', label: 'Pip on his timer' }); seat.append(pip.el); tile.prepend(clock.el);
  let theme = always[0], hover = -1, turning = null;

  const cards = [...always, ...week].filter(id => themes[id]).map(id => {
    const own = week.includes(id), c = document.createElement('label'), input = document.createElement('input'); c.className = 'card';
    Object.assign(input, { type: 'radio', name: 'look', value: id, checked: id === theme }); input.setAttribute('aria-label', themes[id].name + (own ? ', this week' : ''));
    c.append(input, new Clock({ theme: id, text: '', part: .62 }).el); (own ? two : fan).append(c); input.addEventListener('change', () => pick(id));
    return { id, el: c, input, own };
  });
  const spread = cards.filter(c => !c.own), apart = cards.filter(c => c.own);
  let w = 200, h = 84, gap = 90;
  function measure() {
    h = fan.offsetHeight; w = h * 230 / 96; const room = Math.min(deck.clientWidth, w * 4.6);
    gap = Math.min(w * .46, (room - w) / Math.max(1, spread.length - 1)); fan.style.width = `${gap * (spread.length - 1) + w}px`; two.style.width = `${w * 1.62}px`; lay();
  }
  /// A hand of cards. The one under your finger comes up, and the ones beside it a little.
  function lay() {
    const mid = (spread.length - 1) / 2;
    spread.forEach((c, i) => { const on = i === hover, up = hover < 0 ? 0 : [.42, .14, .04][Math.abs(i - hover)] || 0, mine = c.id === theme ? .2 : 0; c.el.style.zIndex = on ? 50 : i; c.el.style.transform = `translate(${i * gap}px,${(i - mid) ** 2 * h * .022 - Math.max(up, mine) * h}px) rotate(${on ? 0 : (i - mid) * 2.2}deg) scale(${on ? 1.08 : 1})`; });
    // What is drawn on them is at the right end, so the first lies on top.
    apart.forEach((c, i) => { const on = i === hover - 100, mine = c.id === theme; c.el.style.zIndex = on ? 5 : 2 - i; c.el.style.transform = `translate(${i * w * .62}px,${(on ? -.24 : mine ? -.14 : i * .1) * h}px) rotate(${on ? 0 : i ? 5 : -4}deg) scale(${on ? 1.08 : 1})`; });
  }
  for (const box of [fan, two]) {
    let down = null, slid = false;
    const find = e => { const x = e.clientX - box.getBoundingClientRect().x; return box === fan ? clamp(Math.floor(x / gap), 0, spread.length - 1) : 100 + (x > w ? 1 : 0); }, card = i => i < 100 ? spread[i] : apart[i - 100];
    box.addEventListener('pointermove', e => { const i = find(e); if (i === hover) return; hover = i; lay(); if (down !== null && Math.abs(e.clientX - down) > 6) { slid = true; pick(card(i).id, true); } });
    box.addEventListener('pointerdown', e => { down = e.clientX; slid = false; hover = find(e); lay(); });
    const off = e => { down = null; if (e.type !== 'pointerup' || e.pointerType !== 'mouse') { hover = -1; lay(); } };
    for (const what of ['pointerup', 'pointercancel', 'pointerleave']) box.addEventListener(what, off);
    box.addEventListener('click', e => { if (!e.detail) return; e.preventDefault(); if (slid) { slid = false; return; } const c = card(find(e)); if (c) pick(c.id); });
    box.addEventListener('dragstart', e => e.preventDefault());
  }
  function pick(id, quick) {
    const who = beside.matches ? over.pip : pip;
    if (id === theme) { if (!who.move && !who.busy) who.squash(3); return; } theme = id; cards.forEach(c => { c.input.checked = c.id === id; }); setTimeout(() => cards.forEach(c => { c.input.checked = c.id === theme; }), 0); lay(); page.theme?.(id);
    const name = () => { clock.set({ theme }); called.textContent = themes[theme].name; };
    if (still.matches || quick) { turning?.cancel(); turning = null; name(); if (quick && !who.move && !who.busy) who.squash(2.4); return; }
    // Up he goes, and it turns over under him.
    const flip = alone => {
      turning?.cancel(); turning = null; const here = !alone && !who.hidden && !who.move && !who.busy; if (here) { who.face('wow'); who.look(0, .8); who.hop(beside.matches ? .5 : .62); }
      turning = tile.animate([{ transform: 'none' }, { transform: 'translateY(12%) rotateX(-90deg)' }], { duration: 130, easing: 'ease-in' }); turning.oncancel = name;
      turning.onfinish = () => {
        name(); turning = tile.animate([{ transform: 'translateY(12%) rotateX(-90deg)' }, { transform: 'translateY(16%) rotateX(-270deg)', offset: .55 }, { transform: 'translateY(0) rotateX(-360deg)' }], { duration: 300 });
        turning.onfinish = () => { turning = null; tile.animate([{ transform: 'none' }, { transform: 'translateY(5%)', offset: .35 }, { transform: 'none' }], { duration: 260, easing: 'ease-out', delay: 60 }); if (here) setTimeout(() => { if (!who.move && !who.busy && !who.hidden) { who.face('happy'); who.look(0, 0); } }, 700); };
      };
    };
    if (!beside.matches) flip(); else if (!over.visit(landing, flip)) flip(true);
  }
  /// Where he stands on it, seen from his place on the wheel: near the right end, and smaller, because it is his timer.
  function landing() { const b = rack.getBoundingClientRect(), a = over.at(), s = Math.min(1, b.height * .82 / over.size()); return { x: b.x + b.width * .91 - a.x, y: b.y + 3 - over.size() * s * .485 - a.y, s }; }
  deck.addEventListener('pointerenter', () => beside.matches && over.peer(true)); deck.addEventListener('pointerleave', () => beside.matches && over.peer(false));
  grab(pip, { area: () => { const b = $('.looks').getBoundingClientRect(); return { left: 0, right: document.documentElement.clientWidth, top: b.top, bottom: b.bottom }; }, mood: () => 'happy' });
  page.seat(seat, pip, { high: .12, arrive() { pip.face('happy'); if (!still.matches) pip.squash(5); }, rest() { pip.act = null; pip.up = 0; pip.x = pip.y = pip.vx = pip.vy = 0; pip.move = null; pip.rides = false; pip.look(0, 0); pip.face('happy'); } });
  // Beside the wheel there is nowhere for him to roll to, so this seat lies on the other one.
  const dock = () => { (beside.matches ? over.hub : rack).append(seat); }; beside.addEventListener('change', dock); dock();
  called.textContent = themes[theme].name; new ResizeObserver(measure).observe(el); measure();
}
