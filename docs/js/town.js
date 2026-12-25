// Hold to build. Holding is working: the longer you hold, the longer the session and the bigger what it puts up.
// Sizes, prizes and the way everything stands are the app's: see Sources/Game.swift, Sources/Town.swift and Art/make-town.py.
import { Ball, clamp, mix, smooth, still, turning, wake } from './ball.js';
import { Clock } from './clock.js';
import { measure } from './trip.js';

/// Every kind of work and what it puts up at 10, 25 and 45 minutes. The row and the island both read this list.
/// `icon` is the picture in the row (img/town/icon-<icon>.webp). Without `up` the same building comes in three sizes.
/// `colors` are the endings of one building in several colors, taken in turn.
const kinds = [
  { work: 'School', icon: 'school', up: ['schoolhouse', 'school', 'campus'] },
  { work: 'Coding', icon: 'lab' },
  { work: 'Music', icon: 'studio' },
  { work: 'Job search', icon: 'bank', up: ['branch', 'bank', 'hq'] },
  { work: 'Reading', icon: 'library' },
  { work: 'Business', icon: 'shop' },
  { work: 'Writing', icon: 'lighthouse' },
  { work: 'Fitness', icon: 'gym' },
  { work: 'Work', icon: 'tower' },
  { work: 'Projects', icon: 'cabin' },
  { work: 'Creative', icon: 'castle' },
  { work: 'Personal', icon: 'home', up: ['cottage', 'home', 'villa'], colors: ['', '-b', '-h'] },
];
/// How many units wide a picture is, where it isn't 3.1: SPAN in Art/make-town.py. And how high above its foot its middle sits, where that isn't .82.
const wide = { hq: 5.4, campus: 4.2, villa: 3.6, 'villa-b': 3.6, 'villa-h': 3.6, oak: 1.9, 'oak-p': 1.9, 'oak-f': 1.9, pine: 1.9, litpine: 1.9, lamp: 1.9, base: 11.4, cab0: .6, cab1: .6, cab2: .6, cab3: .6 };
const high = {};
/// What joins the town when a day is done, in the order the app gives them on a day of four sessions.
const prizes = [{ id: 'wheel', name: 'Ferris wheel' }, { id: 'castle', name: 'castle' }, { id: 'balloon', name: 'balloon' }];
const day = 4;

const minutes = [10, 25, 45], when = [0, .8, 1.9];      // the sizes, and how long you hold for each, in seconds
const scales = [.82, 1, 1.1], lower = { hq: .84, campus: .93 }; // the tallest a little smaller than in the app, so they hide less of what is behind them
const step = 2.2, path = -.2;                           // from plot to plot, and how far the path lies under the grass
const order = [[0, 0], [1, 0], [0, 1], [2, 0], [1, 1], [0, 2], [1, 2], [2, 1], [2, 2]], first = 3; // back to front, so nothing new is hidden
const at = k => { const [i, j] = order[k]; return [(i - 1) * step, (1 - j) * step]; };
const flat = (x, y, z = 0) => [.866 * x + .5 * y, .227 * x - .393 * y - .891 * z]; // the camera of make-town.py
const under = ([x, y]) => [(.393 * x + .5 * y) / .4538, (.227 * x - .866 * y) / .4538]; // and back: the place on the ground under a point on the screen
const hides = (a, b) => { const [i, j] = order[a], [m, n] = order[b]; return j === n + 1 && (i === m || i === m + 1); }; // what stands on plot a is right in front of plot b
const iso = 'matrix(.866,.227,.5,-.393,0,0)', any = (a, b) => a + Math.random() * (b - a), pick = list => list[Math.floor(Math.random() * list.length)];
const make = (tag, name, to) => { const e = document.createElement(tag); if (name) e.className = name; to?.append(e); return e; };

export default function (el, page) {
  const toy = el.querySelector('.toy'), row = el.querySelector('.kinds'), said = el.querySelector('[role=status]'), line = el.querySelector('.sub'), lines = [line.textContent, 'One down! I’m waving from the roof.', 'Halfway! I’m inviting everybody over.', 'One spot left. I’ll go get the band!'];
  /// What the line under the heading says. It counts along, so you know what the fourth one is for.
  const tell = t => { if (line.textContent === t) return; line.style.minHeight = `${line.offsetHeight}px`; line.textContent = t; if (!still.matches) line.animate([{ opacity: 0, transform: 'translateY(5px)' }, { opacity: 1, transform: 'none' }], { duration: 320, easing: 'ease-out' }); };
  // What this month brings is in spoilers.js, and nothing else of it is fetched.
  const world = page.world, { white, ground, dry, trees = ['oak', 'pine'], mark, small = [], afloat } = world.town || {}, bare = new Set(['lamp', 'oak-p', 'oak-f']);
  const known = e => { const [name, w = 1.9, mid, x, y] = [e].flat(); wide[name] ??= w; if (mid) high[name] = mid; if (!/^(oak|pine|litpine)$/.test(name)) bare.add(name); return { name, x, y, fit: 1.5 / w }; };
  const woods = trees.map(e => known(e).name), base = ground ? `base-${world.id}` : 'base', tile = k => ground ? `tile-${world.id}${k % 2 ? '-b' : ''}` : 'tile'; wide[base] = 11.4; if (ground) [base, tile(0), tile(1)].forEach(n => bare.add(n));
  const press = make('button', 'press', toy), mid = make('div', 'mid', toy), afar = make('div', '', mid);
  press.type = 'button'; press.setAttribute('aria-label', 'Hold to build'); if (white && !ground) toy.classList.add('snowy'); if (!dry) toy.classList.add('wet');
  let U = 80, seen = false, near = false, hold = null, down = null, over = null, hovering = false;

  // MARK: Pictures

  /// The names to try for one picture, best first, as in Sources/TownArt.swift.
  const files = (name, dark) => { const s = white && !bare.has(name) ? 's' : ''; return [...new Set([name + (s || dark ? '~' : '') + s + (dark ? 'n' : ''), name + (dark ? '~n' : ''), name])]; };
  const url = n => new URL(`../img/town/${n}.webp`, import.meta.url).href, good = new Map(), kept = new Map(), tops = new Map();
  function image(name, dark, to) {
    const i = make('img', dark ? 'dark' : '', to), tries = good.has(name + dark) ? [good.get(name + dark)] : files(name, dark);
    i.alt = ''; i.draggable = false; i.decoding = 'sync'; i.style.setProperty('--w', wide[name] || 3.1);
    i.onerror = () => { tries.shift(); if (tries.length) i.src = url(tries[0]); }; i.onload = () => good.set(name + dark, tries[0]);
    i.src = url(tries[0]); return i;
  }
  /// Fetched before it is wanted, and only then.
  const fetchOf = (name, dark = false) => { const k = name + dark; if (!kept.has(k)) { const i = image(name, dark); kept.set(k, i.decode().then(() => i, () => i)); } return kept.get(k); };
  /// How high a building reaches above its foot, in units.
  function top(name, scale) {
    if (!tops.has(name)) {
      tops.set(name, 1.9);
      fetchOf(name).then(i => {
        if (!i.naturalWidth) return; const n = 64, c = make('canvas'), p = c.getContext('2d', { willReadFrequently: true }); c.width = c.height = n; p.drawImage(i, 0, 0, n, n);
        const a = p.getImageData(0, 0, n, n).data; let k = 3; while (k < a.length && a[k] < 60) k += 4;
        tops.set(name, (.5 - Math.floor(k / 4 / n) / n) * (wide[name] || 3.1) + (high[name] || .82) * .891);
      });
    }
    return tops.get(name) * scale;
  }

  // MARK: Things that stand on the island

  /// A picture by day and by night. `x` and `y` are where its middle is from the foot, in units on the screen.
  class Look {
    constructor(to, name, { scale = 1, x = 0, y = -(high[name] || .82) * .891 * scale } = {}) { Object.assign(this, { name, scale, x, y }); this.el = make('span', '', to); this.el.style.cssText = `--x:${x};--y:${y}`; this.day = this.fit(image(name, false, this.el)); }
    fit(i) { i.style.setProperty('--w', (wide[this.name] || 3.1) * this.scale); return i; }
    night() { this.dark ||= this.fit(image(this.name, true, this.el)); }
  }
  class Piece {
    constructor(isle, x, y, { looks = [], shade = 1.15, sway = false, heavy = 1, glow, drop, foot = 0 } = {}) {
      Object.assign(this, { isle, foot, sway, heavy, h: 0, vh: 0, flat: 0, vflat: 0, lean: 0, vlean: 0, squeeze: 0, shake: 0, mode: 'still' });
      this.el = make('div', 'piece', isle.el); this.put(x, y, drop);
      this.shade = make('i', 'shade', this.el); this.shade.style.setProperty('--s', shade);
      if (glow) { const g = make('i', 'glow', this.el); for (const k in glow) g.style.setProperty('--' + k, glow[k]); }
      this.body = make('div', 'body', this.el); this.looks = looks.map(([n, o]) => new Look(this.body, n, o));
      isle.pieces.push(this);
    }
    put(x, y, drop) { Object.assign(this, { x, y, drop }); [this.sx, this.sy] = flat(x, y, this.foot); this.z = 200 + Math.round(-y * 20 + x); const s = this.el.style; s.left = `calc(var(--u)*${this.sx})`; s.top = `calc(var(--u)*${this.sy})`; s.zIndex = this.z; }
    show(n) { this.now = n; this.looks.forEach((l, i) => l.el.style.visibility = i === n ? 'visible' : 'hidden'); }
    get shown() { return this.now === undefined ? this.looks : this.looks.slice(this.now, this.now + 1); }
    night() { this.el.style.setProperty('--late', Math.round((this.x - this.y + 7) * 55)); this.shown.forEach(l => l.night()); }
    remove() { this.el.remove(); const all = this.isle.pieces, i = all.indexOf(this); if (i >= 0) all.splice(i, 1); }
    hop(v, lean = 0) { if (still.matches || this.mode === 'held') return; this.vh = v; this.mode = 'air'; this.vlean += lean; stir(); }
    step(dt) {
      if (this.mode === 'held') { this.vh += ((this.high - this.h) * 300 - this.vh * 21) * dt; this.h += this.vh * dt; }
      else if (this.mode === 'air') {
        this.vh -= 58 * dt; this.h += this.vh * dt;
        if (this.h <= 0 && this.vh < 0) { const v = -this.vh, f = this.landed; this.h = this.vh = 0; this.mode = 'still'; this.landed = null; if (f) f(v); else { this.vflat += v * .55; if (v > 4) this.hop(v * .24); } }
      }
      const k = this.sway ? 150 : 460 / this.heavy, c = this.sway ? 7 : 14;
      this.vflat += (-(this.flat - this.squeeze) * k - this.vflat * c) * dt; this.flat = clamp(this.flat + this.vflat * dt, -.24, .36);
      this.vlean += (-this.lean * (this.sway ? 130 : 260) - this.vlean * (this.sway ? 4 : 10)) * dt; this.lean += this.vlean * dt;
      if (this.mode !== 'still' || this.squeeze || Math.abs(this.flat) + Math.abs(this.lean) > .0015 || Math.abs(this.vflat) + Math.abs(this.vlean) > .02) return true;
      this.flat = this.vflat = this.lean = this.vlean = 0; return false;
    }
    draw(t) {
      const drop = this.drop ? this.drop.drop * .891 : 0, s = this.shake, tx = s ? Math.sin(t * 97) * s * .019 : 0, tilt = this.lean + (s ? Math.sin(t * 71) * s * .011 : 0);
      const now = `translate(${tx * U}px,${(drop - this.h) * U}px) rotate(${tilt}rad) scale(${1 + this.flat * .62},${1 - this.flat})`; if (now === this.was) return; this.was = now; this.body.style.transform = now;
      this.shade.style.transform = `translateY(${drop * U}px) ${iso} scale(${1 - clamp(this.h * .12, 0, .3)})`; this.shade.style.opacity = 1 / (1 + Math.max(0, this.h) * .7);
    }
  }
  /// The outline of a plot down to the path, so that it goes down into the clay and not over it. `up` is how far the outline reaches above it.
  const outline = up => {
    const r = .13, c = 1 - r, dots = [], arc = (x, y, a, b) => { for (let k = 0; k <= 5; k++) { const t = mix(a, b, k / 5) * Math.PI / 180; dots.push(flat(x + r * Math.cos(t), y + r * Math.sin(t), path)); } };
    arc(-c, -c, 210, 270); arc(c, -c, 270, 360); arc(c, c, 0, 30);
    return `polygon(${[[-1.55, -up], [-1.55, dots[0][1]], ...dots, [1.55, dots.at(-1)[1]], [1.55, -up]].map(([x, y]) => `${(x / 3.1 + .5) * 100}% ${(y / 3.1 + .5) * 100}%`).join()})`;
  }, edge = outline(1.5);
  class Plot {
    constructor(isle, k) {
      [this.x, this.y] = at(k); const [sx, sy] = flat(this.x, this.y); Object.assign(this, { sx, sy, drop: 0, v: 0, want: 0 });
      const p = make('div', 'plot', isle.el); p.style.cssText = `left:calc(var(--u)*${sx});top:calc(var(--u)*${sy});z-index:${20 + Math.round(-this.y * 3 + this.x)}`;
      const clip = make('div', 'tile', p); clip.style.clipPath = edge; this.in = make('i', '', clip); this.look = new Look(this.in, tile(k), { y: .2 * .891 });
    }
    step(dt) { this.v += ((this.want - this.drop) * 720 - this.v * 24) * dt; this.drop = clamp(this.drop + this.v * dt, -.09, .19); if (Math.abs(this.want - this.drop) > .0008 || Math.abs(this.v) > .01) return true; this.drop = this.want; this.v = 0; return false; }
    draw() { const now = `translateY(${this.drop * .891 * U}px)`; if (now !== this.was) this.in.style.transform = this.was = now; }
  }
  class Isle {
    constructor(n) {
      Object.assign(this, { pieces: [], x: 0, y: 0, scale: 1, sink: 0, vsink: 0, tilt: 0, vtilt: 0 }); this.el = make('div', 'isle', mid);
      if (!dry) for (const n of [0, 1]) { const f = make('div', 'foam', this.el); make('i', '', f); make('i', 'more', f); }
      make('i', 'under', this.el); make('i', 'under', this.el); this.base = new Look(this.el, base, { y: 0 }); this.base.el.style.zIndex = 1;
      this.plots = order.map((_, k) => new Plot(this, k)); let turn = n;
      const tree = (x, y, scale, foot = path) => new Piece(this, x, y, { foot, looks: [[woods[turn++ % woods.length], { scale }]], shade: .33 * scale, sway: true });
      for (const [x, y, s] of [[-3.46, 3.4, 1], [-1.05, 3.48, .95], [1.1, 3.48, .9], [3.4, 3.44, .86], [-3.46, -1.35, .85], [-3.32, -3.3, .78]]) tree(x + any(-.05, .05), y, s * any(.95, 1.06));
      for (const [x, y] of [[1.1, 1.1], [-1.1, 1.1], [-1.1, -1.1], [1.1, -1.1]]) new Piece(this, x, y, { looks: [['lamp', { scale: .92 }]], shade: .16, sway: true, glow: { gx: -1.15, gy: -1.42, gw: 2.3, gh: 2.1 } });
      // The one thing by the water has a little land of its own. The small ones stand along the right, between the plots.
      if (mark) { const m = known(mark); this.mark = new Piece(this, -4.1, .55, { foot: path, looks: [[m.name, { scale: .9 }]], shade: .95, heavy: 1.6 }); }
      small.map(known).forEach((e, i) => new Piece(this, e.x ?? 3.42, e.y ?? [-1.1, 1.1][i], { foot: path, looks: [[e.name, { scale: e.fit }]], shade: .42, sway: true }));
      if (afloat) { const e = known(afloat), p = new Piece(this, .9, 7.3, { foot: -1.14, looks: [[e.name, { scale: e.fit * 1.25 }]], shade: 0, sway: true }); if (!dry) p.el.classList.add('bobs'); }
      if (!n) ['tower', 'villa-h', 'library'].forEach((name, k) => this.stand(k, [[name, {}]]));
      else for (let k = 0; k < first; k++) for (const [x, y, s] of [[-.5, .5, 1.05], [.5, .42, .9], [-.42, -.42, .88], [.36, -.5, 1]]) if (n + k & 1 || x > 0 || y > 0) { turn += Math.random() < .5; tree(at(k)[0] + x + any(-.1, .1), at(k)[1] + y + any(-.1, .1), s, 0).drop = this.plots[k]; }
      for (let k = 0; k < first; k++) this.plots[k].full = true;
    }
    stand(k, looks, more = {}) { const [x, y] = at(k); return new Piece(this, x, y, { looks, drop: this.plots[k], glow: {}, ...more }); }
    night() { this.base.night(); this.plots.forEach(p => p.look.night()); this.pieces.forEach(p => p.night()); }
    step(dt) {
      let busy = false; for (const p of this.plots) busy = p.step(dt) || busy; for (const p of [...this.pieces]) busy = p.step(dt) || busy;
      this.vsink += (-this.sink * 330 - this.vsink * 15) * dt; this.sink += this.vsink * dt; this.vtilt += (-this.tilt * 300 - this.vtilt * 12) * dt; this.tilt += this.vtilt * dt;
      return busy || Math.abs(this.sink) + Math.abs(this.vsink) * .1 > .001 || Math.abs(this.tilt) > .0001 || Math.abs(this.vtilt) > .001;
    }
    draw(t) {
      this.plots.forEach(p => p.draw()); this.pieces.forEach(p => p.draw(t));
      this.el.style.transform = `translate(${this.x * U}px,${(this.y + this.sink) * U}px) rotate(${this.tilt}rad) scale(${this.scale})`;
    }
  }

  // MARK: One clock for all of it, and it stops when nothing moves

  let isle, old, t = 0; const plays = new Set();
  const stage = {
    step(dt) {
      t += dt; let busy = false;
      for (const p of [...plays]) { p.t += dt; const k = clamp(p.t / p.long, 0, 1); p.do(k, dt); if (k === 1) { plays.delete(p); p.end?.(); } }
      if (hold) { charge(dt); busy = true; }
      for (const i of [isle, old]) if (i) { let on = false; for (let left = dt; left > 1e-6; left -= .008) on = i.step(Math.min(left, .008)); i.draw(t); busy = on || busy; }
      const p = isle.plots[where]; pips.style.transform = `translateY(${(p.drop * .891 + isle.sink) * U}px)`; // he goes up and down with his plot
      follow(dt);
      return busy || plays.size || tag.on ? undefined : false;
    },
  };
  const stir = () => wake(stage);
  /// Something that takes a while: `run` gets 0 to 1. With reduced motion it is simply done.
  function play(long, run, end) { if (still.matches) { run(1, 0); end?.(); return; } const p = { t: 0, long, do: run, end }; plays.add(p); stir(); return p; }

  // MARK: Pip

  const pips = make('div', 'pips', mid), seat = make('div', 'seat', pips), pip = new Ball({ label: 'Pip, on the island' }); seat.append(pip.el);
  let where = first, roll = null, stirred = 0, later = 0, watch = null, tall = 1.12;
  /// The middle of him when he sits on a plot, from the middle of the island, in units.
  const sit = k => { const [x, y] = at(k), [sx, sy] = flat(x - .02, y - .06); return [sx, sy - tall * .42]; };
  function sitAt(k) { where = k; const [x, y] = sit(k); seat.style.translate = `calc(var(--u)*${x} - 50%) calc(var(--u)*${y} - 50%)`; }
  /// He rolls over to another plot, once round on the way, and it gives a little under him.
  function goTo(k, { long = .5, high = .1 } = {}) {
    if (k === where) return;
    const [ax, ay] = sit(where), [bx, by] = sit(k), sx = (ax - bx) * U + pip.x, sy = (ay - by) * U + pip.y, far = Math.hypot(sx, sy) || 1;
    if (roll) plays.delete(roll); roll = null; sitAt(k); measure();
    if (still.matches || pip.hidden) { pip.x = pip.y = pip.up = 0; pip.draw(); return; }
    let was = 0; const turn = 2 * Math.PI * pip.r / far; pip.act = null; pip.rides = true; pip.x = sx; pip.y = sy;
    roll = play(long, q => {
      const e = smooth(q, -.35, 1) * 1.0, e0 = smooth(0, -.35, 1), n = (e - e0) / (1 - e0), d = n - was; was = n;
      pip.x = sx * (1 - n); pip.y = sy * (1 - n); pip.roll(-sx * d * turn, -sy * d * turn); pip.up = high * 4 * q * (1 - q); wake(pip);
    }, () => { roll = null; pip.rides = false; pip.x = pip.y = pip.up = 0; pip.w = [0, 0, 0]; pip.squash(3.5); isle.plots[k].v += 1.3; wake(pip); });
  }
  /// The plots with nothing on them, in the order they fill up, without the one that is about to be taken.
  const free = no => order.map((_, k) => k).filter(k => !isle.plots[k].full && k !== no);
  /// How many stand right in front of a plot.
  const before = (k, no) => order.filter((_, q) => (isle.plots[q].full || q === no) && hides(q, k)).length;
  /// A free one for him, close by and with as little as possible in front of it.
  const spot = no => { const [x, y] = at(where), cost = k => Math.hypot(at(k)[0] - x, at(k)[1] - y) + before(k, no) * 5; return free(no).sort((a, b) => cost(a) - cost(b))[0]; };
  const mood = (face, back = 0) => { clearTimeout(later); stirred = performance.now(); pip.face(face); if (back) later = setTimeout(() => pip.face('happy'), back); };
  function gaze() {
    const [x, y] = sit(where), to = hold ? [hold.piece.sx, hold.piece.sy - hold.piece.h - .7] : watch ? [watch.sx, watch.sy - watch.h - .4] : over;
    if (to) pip.look((to[0] - x) / 3.2, (to[1] - y) / 2.6); else pip.look(0, 0);
  }
  page.seat(seat, pip, {
    high: .06, low: .9,
    arrive() { mood('hello', 1300); isle.plots[where].v += 2.2; isle.vsink += .5; stir(); },
    rest() { clearTimeout(later); if (roll) plays.delete(roll); roll = null; pip.x = pip.y = pip.vx = pip.vy = pip.up = pip.flat = pip.vflat = 0; pip.act = null; pip.rides = false; pip.M = turning([0, 0, 0]); pip.w = [0, 0, 0]; pip.gaze = [0, 0]; pip.goal = [0, 0]; pip.face('happy'); pip.draw(); },
  });

  // MARK: The timer over it

  const face = new Clock({ part: 0, text: '10 min' }), tag = { el: make('div', 'tag', mid), on: false, y: 0, size: 1, half: .7, room: 5, tall: .5 }; tag.el.append(face.svg);
  /// It keeps to the roof of what goes up, and never climbs into the words.
  function follow(dt) {
    const p = tag.piece; if (!tag.on || !p) return; const look = p.shown[0], room = tag.room - tag.half - .1;
    const y = Math.max(tag.tall - 4.2, p.sy - p.h - top(look.name, look.scale) * (1 - p.flat) - .16); tag.y = tag.fresh ? y : mix(tag.y, y, 1 - Math.exp(-dt * 22)); tag.fresh = false;
    tag.el.style.transform = `translate(${clamp(p.sx, -room, room) * U}px,${tag.y * U}px) scale(${tag.size})`;
  }
  const time = min => face.set({ part: min / minutes[2], text: `${min} min` });

  // MARK: Holding

  let built = 0, days = 0, count = 0, phase = 'ready', wants = false, ready = null, kind = 0, chosen = false;
  const names = k => { const c = k.colors ? k.colors[count % k.colors.length] : ''; return (k.up || [k.icon, k.icon, k.icon]).map((n, i) => [n + c, { scale: k.up ? lower[n] || 1 : scales[i] }]); };
  /// The plot under your hand, or the free one nearest to it.
  const aim = () => { const [x, y] = under(over), far = k => Math.hypot(at(k)[0] - x, at(k)[1] - y); return free().sort((a, b) => far(a) - far(b))[0]; };
  const lure = () => { if (phase !== 'ready' || hold || still.matches) return; const k = hovering && over ? aim() : -1; if (k === lure.k) return; lure.k = k; isle.plots.forEach((p, n) => p.want = n === k ? -.07 : 0); stir(); };
  /// The one that would go up next stands by, unseen, so it is there the moment you press.
  function prepare() {
    if (hold) return; ready?.remove(); ready = null; if (phase !== 'ready' || built >= day) return;
    const looks = names(kinds[kind]); looks.forEach(([n]) => top(n, 1));
    ready = isle.stand(free()[0], looks); ready.show(-1); ready.el.style.visibility = 'hidden'; ready.kind = kinds[kind]; lure();
  }
  function lift(byHand = down && !down.key) {
    if (hold) return; stirred = performance.now();
    if (phase !== 'ready') { wants = true; isle.vsink += .35; stir(); hurry(); return; }
    if (!ready) prepare(); const piece = ready, k = byHand && over ? aim() : free()[0]; ready = null; if (!piece) return; piece.put(...at(k), isle.plots[k]); isle.plots.forEach(p => p.want = 0); lure.k = -1;
    piece.el.style.visibility = ''; hold = { piece, k, t: 0, size: -1, min: 0, plot: isle.plots[k], from: where };
    hold.plot.v += 1.2; piece.mode = still.matches ? 'still' : 'held'; piece.high = 0; Object.assign(tag, { piece, on: true, fresh: true, size: 1 }); tag.el.classList.add('on'); el.classList.add('busy');
    if (built === day - 2) [isle.base, ...isle.plots.map(p => p.look), ...isle.pieces.flatMap(p => p.shown)].forEach(l => fetchOf(l.name, true)); // evening is near
    mood('wow'); if (k === where || hides(k, where)) goTo(spot(k), { long: .46, high: .16 }); charge(0); stir();
  }
  /// It rises off its plot and gets restless just before it turns into something bigger.
  function charge(dt) {
    const h = hold, p = h.piece; if (!h.set) h.t += dt; const size = h.t >= when[2] ? 2 : h.t >= when[1] ? 1 : 0, last = size === 2, part = last ? clamp((h.t - when[2]) / 1.2, 0, 1) : (h.t - when[size]) / (when[size + 1] - when[size]);
    const min = last ? minutes[2] : Math.floor(mix(minutes[size], minutes[size + 1], part)); if (min !== h.min) time(h.min = min);
    if (size !== h.size) {
      h.size = size; h.beat = h.t + .75; h.beats = 0; p.heavy = 1 + size * .35; p.show(size); if (size) mood(last ? 'wow' : 'wait');
      if (!still.matches) {
        navigator.vibrate?.(size ? 14 : 8); p.flat = size ? .2 : .36; p.vflat = size ? -9 : -8; p.vh += size ? 5.5 : 7;
        if (size) { h.plot.v += 1.4; isle.vsink += .25 * size; bits(p, 4 + size * 2, .7); play(.3, k => tag.size = 1 + .16 * Math.sin(k * Math.PI)); }
      }
    }
    if (still.matches) return;
    // There is nothing bigger, but it can hardly wait: a jolt to one side, then the other, sooner and harder the longer you hold.
    if (last && h.t > h.beat) {
      const n = ++h.beats, hard = 1 - Math.exp(-n / 5); h.beat = h.t + .68 - .3 * hard; navigator.vibrate?.(6);
      p.vlean += (n % 2 ? 1 : -1) * (1 + 1.5 * hard); p.flat = .05 + .08 * hard; p.vflat = -4 - 4 * hard; p.vh += 1.4 + 2.4 * hard; h.plot.v += 1 + hard; isle.vsink += .15 + .3 * hard; bits(p, 2 + Math.round(4 * hard), .55 + .3 * hard);
      play(.24, k => tag.size = 1 + (.05 + .07 * hard) * Math.sin(k * Math.PI)); if (n % 4 === 2 && !roll && !pip.act && !pip.hidden) pip.hop(.12);
    }
    const strain = last ? .5 + .5 * (1 - Math.exp(when[2] / 2 - h.t / 2)) : part * part; p.high = [.42, .74, .98][size] + .18 * strain; p.squeeze = .07 * strain; p.shake = strain * (1 + size * .35); h.plot.want = .11 + .02 * size + .02 * strain;
    gaze();
  }
  const unhand = () => { tag.on = false; tag.el.classList.remove('on'); el.classList.remove('busy'); };
  function land(keep = true) {
    if (!hold) return; const h = hold, p = h.piece; hold = null; p.squeeze = p.shake = 0; h.plot.want = 0;
    if (!keep) { // the page was only being scrolled
      unhand(); play(.16, k => { p.body.style.opacity = 1 - k; }, () => { p.remove(); prepare(); }); goTo(h.from); mood('happy'); return;
    }
    built++; count++; h.plot.full = true; const { size, min } = h, last = built === day; if (last) { phase = 'evening'; p.shown.forEach(l => fetchOf(l.name, true)); }
    const grand = size === 1 && count % 5 === 4; // now and then a usual one comes out grander, as in the app
    said.textContent = `${p.kind.work}, ${min} minutes. Built.`; if (!last) tell(lines[built]); watch = p; gaze(); mood('wow');
    const landed = v => {
      thud(p, [.62, .92, 1.3][size] * clamp(v / 11, .55, 1.25)); if (grand) { p.show(2); p.heavy = 1.7; if (!still.matches) { p.flat = .3; p.vflat = -9; } bits(p, 9, 1.1); }
      setTimeout(() => { if (tag.piece === p && hold?.piece !== p) { unhand(); } }, 420); setTimeout(() => { if (watch === p) watch = null; gaze(); }, 700);
      if (last) evening();
    };
    if (still.matches) { p.h = 0; landed(9); } else { p.mode = 'air'; p.vh = Math.max(p.vh, 0) * .3 + 2.6; p.vlean += any(-1, 1) * (.35 + size * .15); p.landed = landed; }
    if (chosen) prepare(); else choose((kind + 1) % kinds.length); stir();
  }
  function cheer(power) { if (pip.hidden) return; mood('cheer', 1500); if (!roll && !pip.act) pip.hop(.12 + .13 * power); }
  /// It comes down, and everything around feels it, the near ones first.
  function thud(p, power) {
    const own = p.isle; if (still.matches) { cheer(power); return stir(); } navigator.vibrate?.(Math.round(12 + power * 16));
    p.vflat += 5.4 * power / Math.sqrt(p.heavy); p.drop.v += 4.4 * power; own.vsink += 1.5 * power; own.vtilt += (p.sx * .0042 + any(-.004, .004)) * power * 1.6;
    for (const o of own.pieces) if (o !== p && o !== ready) { const d = Math.hypot(o.x - p.x, o.y - p.y), lean = any(.7, 1.3) * 3.6 * power / (1 + d * .26) * Math.sign(o.sx - p.sx || 1); setTimeout(() => o.sway ? o.hop(1.1 * power / (1 + d * .3), lean) : o.hop(3.1 * power / (1 + d * .34) * any(.85, 1.15), any(-.5, .5) * power), d * 34); }
    for (const q of own.plots) if (q !== p.drop) { const d = Math.hypot(q.x - p.x, q.y - p.y); setTimeout(() => { q.v += 1.5 * power / (1 + d * .5); stir(); }, d * 30); }
    setTimeout(() => cheer(power), 40 + Math.hypot(at(where)[0] - p.x, at(where)[1] - p.y) * 34);
    dust(p, power); if (power > .7) bits(p, Math.round(5 + power * 5), power); stir();
  }
  function dust(p, power) {
    const n = Math.round(9 + power * 6), turn = any(0, 6);
    for (let i = 0; i < n; i++) {
      const a = turn + i / n * 6.283 + any(-.2, .2), far = any(1.25, 1.75) + power * .35, [x0, y0] = flat(Math.cos(a) * .85, Math.sin(a) * .8), [x1, y1] = flat(Math.cos(a) * far, Math.sin(a) * far), s = any(.6, 1.25) * (.75 + power * .35), b = make('i', 'puff', p.el);
      b.style.zIndex = Math.sin(a) > 0 ? -1 : 2;
      b.animate([{ opacity: 0, transform: `translate(${x0 * U}px,${y0 * U}px) scale(${s * .3})` }, { opacity: .95, transform: `translate(${mix(x0, x1, .5) * U}px,${(mix(y0, y1, .5) - .06) * U}px) scale(${s * .95})`, offset: .22 }, { opacity: 0, transform: `translate(${x1 * U}px,${(y1 - .2 - power * .1) * U}px) scale(${s * 1.3})` }], { duration: any(520, 760) + power * 120, easing: 'cubic-bezier(.1,.7,.3,1)' }).onfinish = () => b.remove();
    }
  }
  const earth = white ? ['#fff', '#e9f1fa', '#dce8f5', '#bfe0a8'] : ['#b9dd9a', '#a5cf86', '#e8d3b4', '#f1e6d6'];
  /// Where the ground has colors of its own, what flies up has them too.
  async function soil() {
    const dot = (i, x, y) => { const c = make('canvas'), p = c.getContext('2d', { willReadFrequently: true }); c.width = c.height = 1; p.drawImage(i, i.naturalWidth * x, i.naturalHeight * y, 3, 3, 0, 0, 1, 1); return [...p.getImageData(0, 0, 1, 1).data].slice(0, 3); };
    const [a, b] = await Promise.all([fetchOf(tile(0)), fetchOf(base)]); if (!a.naturalWidth || !b.naturalWidth) return; const top = dot(a, .5, .44), clay = dot(b, .348, .635), css = (c, to, k) => `rgb(${c.map(v => Math.round(mix(v, to, k))).join()})`;
    earth.splice(0, 9, css(top, 0, 0), css(top, 0, .12), css(clay, 0, 0), css(clay, 255, .3)); [['--puff', .72], ['--puff2', .42], ['--puff3', .1]].forEach(([n, k]) => toy.style.setProperty(n, css(clay, 255, k)));
  }
  /// Bits of clay, thrown up and coming down again.
  function bits(p, n, power, colors = earth, high = 1) {
    if (still.matches) return;
    for (let i = 0; i < n; i++) {
      const a = any(0, 6.283), r = any(.7, 1), out = any(.5, 1.3) * power, up = any(3.4, 6) * Math.sqrt(power) * high, g = 17, long = 2 * up / g, [x0, y0] = flat(Math.cos(a) * r, Math.sin(a) * r), [dx, dy] = flat(Math.cos(a) * out, Math.sin(a) * out), s = any(.7, 1.7), turn = any(-500, 500), f = [], b = make('i', 'crumb', p.el);
      b.style.background = pick(colors); b.style.zIndex = Math.sin(a) > 0 ? -1 : 3;
      for (let k = 0; k <= 10; k++) { const q = k / 10, T = q * long; f.push({ opacity: q < .8 ? 1 : (1 - q) * 5, transform: `translate(${(x0 + dx * q * 1.5) * U}px,${(y0 + dy * q * 1.5 - (up * T - g / 2 * T * T) * .6) * U}px) rotate(${turn * q}deg) scale(${s})` }); }
      b.animate(f, { duration: long * 1000 }).onfinish = () => b.remove();
    }
  }

  // MARK: The day is done

  let skip = null, mayHurry = false; const rests = ms => new Promise(go => { const w = setTimeout(go, ms); skip = () => { clearTimeout(w); go(); }; }), hurry = () => { if (mayHurry) skip?.(); };
  const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), blend = (a, b, k) => a.map((c, i) => c.map((v, n) => mix(v, b[i][n], k)));
  const light = ['#b4def2', '#e6f3ec', '#fff3d4'].map(h => rgb(h).map((v, i) => mix(v, rgb(world.tint)[i], .14))), gold = ['#a9a4dc', '#f0b9b0', '#ffdcb4'].map(rgb), w = world.night, dark = [w[3], w[1], w[2]].map(rgb);
  let sky = 0; const skyTo = (to, long) => { const from = sky; play(long, k => { sky = mix(from, to, smooth(k)); page.borrow('afternoon', sky < .5 ? blend(light, gold, sky * 2) : blend(gold, dark, sky * 2 - 1), Math.max(0, sky * 2 - 1)); }, () => to || page.borrow('afternoon', null)); }; // the first of these are the page's own, so nobody sees it change hands

  async function evening() {
    const prize = prizes[days % prizes.length], some = parts(prize.id); let [place, his] = free(); if (before(his, place) > before(place, his)) [place, his] = [his, place]; mayHurry = false; some.forEach(n => { fetchOf(n); fetchOf(n, true); });
    await rests(620); if (!pip.hidden) { mood('cheer'); pip.lap(); }
    await rests(500); isle.night(); await rests(60); skyTo(1, 2.1); el.classList.add('eve'); isle.el.classList.add('lit');
    await rests(900); goTo(his, { long: .55, high: .3 }); await rests(700); mood('wow'); await Promise.all(some.flatMap(n => [fetchOf(n), fetchOf(n, true)]));
    await arrive(prize.id, place); days++; tell(said.textContent = `We built a ${prize.name}! Hit it, ducks!`);
    await rests(900); mayHurry = true; if (!wants && seen) await rests(4600);
    await morning();
  }
  const parts = id => id === 'wheel' ? ['wheel-back', 'wheel-rim', 'wheel-front', 'cab0', 'cab1', 'cab2', 'cab3'] : [id];
  /// Each prize has its own way of getting there.
  function arrive(id, k) {
    const p = isle.stand(k, id === 'wheel' ? [] : [[id, { scale: 1.12 }]], { heavy: 1.9, shade: id === 'balloon' ? .6 : 1.25 }); if (id === 'wheel') wheel(p);
    p.night(); p.drop.full = true; watch = p; const party = ['#ff6074', '#ffc65a', '#9fd0f5', '#bfe3a5', '#ffffff'];
    const set = power => { thud(p, power); bits(p, 22, 1.35, party, 1.5); setTimeout(() => { if (watch === p) watch = null; gaze(); }, 1300); };
    if (still.matches) { stir(); return Promise.resolve(); }
    return new Promise(go => {
      if (id === 'castle') { // up out of the ground
        const hide = make('div', 'tile', p.el); hide.style.clipPath = outline(4.5); hide.style.zIndex = 1; hide.append(p.body); p.body.style.left = p.body.style.top = '50%'; p.h = -2.6;
        play(1.5, (q, dt) => { p.h = -2.6 * (1 - q) ** 2; p.lean = Math.sin(t * 60) * .012 * (1 - q); p.drop.want = .1; isle.vsink += Math.sin(t * 90) * .16; if (Math.random() < dt * 9) dust(p, .25); gaze(); }, () => { p.h = p.lean = p.drop.want = 0; p.el.append(p.body); p.body.style.left = p.body.style.top = ''; hide.remove(); set(1.1); go(); });
      } else if (id === 'balloon') { // down on the evening air
        play(2.6, q => { const e = 1 - (1 - q) ** 2.4; p.h = 5.6 * (1 - e); p.lean = Math.sin(q * 9) * .09 * (1 - q); p.body.style.left = `${Math.sin(q * 5.2) * 1.3 * (1 - e) * U}px`; p.body.style.opacity = smooth(q, 0, .12); gaze(); }, () => { p.h = 0; p.body.style.left = ''; set(.5); bob(p); go(); });
      } else { // straight down, and the whole block knows it
        p.h = 7; p.body.style.opacity = 0; play(.75, () => { p.h = 7; gaze(); }, () => { p.body.style.opacity = ''; p.mode = 'air'; p.vh = -4; p.landed = () => { set(1.55); p.el.classList.add('turns'); go(); }; });
      }
    });
  }
  /// A balloon never quite sits still.
  let floats = null; function bob(p) { let T = 0; floats = { step(dt) { if (p.isle !== isle) { floats = null; return false; } if (!seen) return false; T += dt; p.h = .22 * (1 - Math.cos(T * .9)) * Math.min(1, T / 2); p.draw(t); } }; wake(floats); }
  /// Two rings with eight cabins between them, on the plane they turn in: across is x, down is height.
  function wheel(p) {
    const plane = (x, y) => { const e = make('div', 'plane', p.body); e.style.translate = `calc(var(--u)*${x}) calc(var(--u)*${-1.12 * .891 + y})`; return e; };
    const rim = y => { const l = new Look(make('div', 'flat', make('div', 'turn', plane(...flat(0, y)))), 'wheel-rim', { y: .3 * .891 }); [l.dx, l.dy] = flat(0, y, 1.12); return l; };
    const cabin = n => { const turn = make('div', 'turn', plane(0, 0)); turn.style.setProperty('--n', n); const l = new Look(make('div', 'flat', make('div', 'back', make('div', 'arm', turn))), `cab${n % 4}`, { y: .09 * .891 }), a = n * Math.PI / 4; [l.dx, l.dy] = flat(.86 * Math.cos(a), 0, 1.12 - .86 * Math.sin(a)); return l; };
    p.looks.push(new Look(p.body, 'wheel-back'), rim(.2)); for (let n = 0; n < 8; n++) p.looks.push(cabin(n)); p.looks.push(rim(-.2), new Look(p.body, 'wheel-front'));
  }

  /// The done day goes out on the water, where you can see it, and a fresh block comes in under him.
  const slots = () => { const side = clamp((innerWidth / U - 9.6) / 2, 0, 2.3); return side > 1.2 ? [[4 + side * .85, 2.1, .24], [-4.5 - side, -1.7, .22], [4.7 + side, -2.1, .2]] : [[4.2, 1.95, .16], [3.05, 2.85, .16]]; }, done = [];
  async function morning() {
    const was = isle; phase = 'morning'; await Promise.all([base, tile(0), tile(1)].map(n => fetchOf(n)));
    old = was; watch = null; built = 0; const fresh = new Isle(days); mid.insertBefore(fresh.el, pips); fresh.y = 1.1; fresh.scale = .94; fresh.el.style.opacity = 0; isle = fresh;
    if (done.length >= slots().length) { const gone = done.shift(); gone.el.animate([{ opacity: 1 }, { opacity: 0 }], 500).onfinish = () => gone.el.remove(); }
    const slot = slots().findIndex((_, n) => !done.some(d => d.slot === n)), to = slots()[slot];
    el.classList.remove('eve'); was.el.classList.remove('lit'); skyTo(0, 1.15); mood('wow'); if (where === free()[0]) pip.hop(.6); else goTo(free()[0], { long: .95, high: .75 });
    await new Promise(go => play(1.05, k => {
      const a = smooth(k, 0, .95), b = 1 - (1 - smooth(k, .12, 1)) ** 2; was.x = to[0] * a; was.y = to[1] * a; was.scale = mix(1, to[2], a);
      fresh.y = 1.1 * (1 - b); fresh.scale = mix(.94, 1, b); fresh.el.style.opacity = smooth(k, .1, .45);
    }, go));
    fresh.el.style.opacity = ''; lure.k = -1; done.push(keep(was, slot)); was.el.remove(); old = null; mood('cheer', 1200);
    phase = 'ready'; mayHurry = false; tell('Morning. Hold to start today’s first building.'); prepare(); stir(); if (wants) { wants = false; lift(); if (!down) setTimeout(() => land(), 260); }
  }
  /// A finished block as two small drawings, one for day and one for night.
  function keep(i, slot) {
    const box = make('div', 'afar', afar), [x, y, s] = slots()[slot], size = Math.ceil(11.4 * U * s * Math.min(2, devicePixelRatio || 1)), p = size / 11.4; box.style.transform = `translate(calc(var(--u)*${x}),calc(var(--u)*${y})) scale(${s})`;
    const all = [{ looks: [i.base], sx: 0, sy: 0 }, ...i.plots.map(o => ({ looks: [o.look], sx: o.sx, sy: o.sy, z: o.y })).sort((a, b) => b.z - a.z), ...i.pieces.map(o => ({ looks: o.shown, sx: o.sx, sy: o.sy, z: o.z })).sort((a, b) => a.z - b.z)];
    for (const night of [false, true]) {
      const c = make('canvas', '', box), g = c.getContext('2d'); c.width = c.height = size; g.imageSmoothingQuality = 'high';
      if (!dry) for (const [out, a] of [[.95, .4], [.45, .6]]) { g.setTransform(.866 * p, .227 * p, .5 * p, -.393 * p, size / 2, size / 2 + 1.016 * p); g.fillStyle = `rgba(255,255,255,${a * (night ? .3 : 1)})`; g.beginPath(); g.roundRect(-3.77 - out, -3.77 - out, 7.54 + 2 * out, 7.54 + 2 * out, .62 + out); g.roundRect(-5.13 - out, -.48 - out, 2.06 + 2 * out, 2.06 + 2 * out, .55 + out); g.fill(); g.setTransform(1, 0, 0, 1, 0, 0); }
      for (const o of all) for (const l of o.looks) { const img = night ? l.dark : l.day, W = (wide[l.name] || 3.1) * l.scale; if (img?.naturalWidth) g.drawImage(img, (o.sx + l.x + (l.dx || 0) - W / 2 + 5.7) * p, (o.sy + l.y + (l.dy || 0) - W / 2 + 5.7) * p, W * p, W * p); }
    }
    return { el: box, slot };
  }

  // MARK: Hands

  let held = 0, byHand = -1e4;
  press.addEventListener('pointerdown', e => {
    if (e.button || down) return; down = { id: e.pointerId, x: e.clientX, y: e.clientY }; byHand = performance.now(); point(e);
    if (e.pointerType === 'touch') held = setTimeout(() => { held = 0; lift(); }, 85); else { press.setPointerCapture(e.pointerId); lift(); }
  });
  press.addEventListener('pointermove', e => { if (held && Math.hypot(e.clientX - down.x, e.clientY - down.y) > 9) { clearTimeout(held); held = 0; down = null; } if (!hold) point(e); });
  const up = e => {
    if (!down || e.pointerId !== down.id) return; byHand = performance.now(); const tapped = held; clearTimeout(held); held = 0; down = null;
    if (e.type === 'pointercancel') { if (hold) land(hold.t > .4); return; } // a swipe is only a swipe, but work is never lost
    if (tapped) lift(true); land(); if (e.pointerType === 'touch') { over = null; }
  };
  press.addEventListener('pointerup', up); press.addEventListener('pointercancel', up);
  press.addEventListener('touchmove', e => { if (hold?.t > .3 && e.cancelable) e.preventDefault(); }, { passive: false }); // once it is well on its way up, the page stays put
  press.addEventListener('contextmenu', e => e.preventDefault());
  press.addEventListener('keydown', e => { if (e.key !== ' ' && e.key !== 'Enter') return; e.preventDefault(); if (e.repeat || down) return; down = { key: e.key }; lift(); });
  press.addEventListener('keyup', e => { if (e.key !== ' ' && e.key !== 'Enter') return; e.preventDefault(); if (down?.key === e.key) { down = null; land(); } });
  press.addEventListener('click', () => { if (performance.now() - byHand < 700) return; lift(); if (hold) { hold.t = when[1]; hold.set = true; charge(0); } setTimeout(() => land(), 380); }); // a screen reader only clicks
  const letGo = () => { if (down) { down = null; clearTimeout(held); held = 0; land(); } }; press.addEventListener('blur', () => down?.key && letGo()); addEventListener('blur', letGo);

  /// He looks at what you point at.
  function point(e) { const b = mid.getBoundingClientRect(); over = [(e.clientX - b.x) / U, (e.clientY - b.y) / U]; stirred = performance.now(); if (pip.mood === 'rest') mood('wow', 500); if (!hold) lure(); if (!hold && !watch) gaze(); }
  press.addEventListener('pointerenter', e => { if (e.pointerType === 'mouse') hovering = true; });
  press.addEventListener('pointerleave', () => { over = null; hovering = false; lure(); gaze(); });

  // MARK: What the work is

  const puck = make('i', 'puck', row); row.style.setProperty('--many', kinds.length);
  kinds.forEach((k, n) => {
    const l = make('label', 'kind', row), i = make('input', '', l), p = make('img', '', l); i.type = 'radio'; i.name = 'kind-of-work'; i.value = n; i.checked = !n; p.alt = ''; p.src = url('icon-' + k.icon); make('span', '', l).textContent = k.work; k.input = i;
    i.addEventListener('change', () => { chosen = true; choose(n); if (!hold) { stirred = performance.now(); pip.look(0, 1); setTimeout(gaze, 650); } });
  });
  function choose(n) {
    kind = n; kinds[n].input.checked = true; puck.style.setProperty('--n', n); const l = kinds[n].input.parentElement;
    if (row.scrollWidth > row.clientWidth) row.scrollTo({ left: l.offsetLeft - (row.clientWidth - l.offsetWidth) / 2, behavior: still.matches ? 'instant' : 'smooth' });
    if (near) { names(kinds[n]).forEach(([p]) => fetchOf(p)); names(kinds[(n + 1) % kinds.length]).forEach(([p]) => fetchOf(p)); prepare(); }
  }

  // MARK: Until when it looks like this

  const until = el.querySelector('.until'), after = (d, n) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);
  let ends = after(page.today, 1); while (page.worldOn(ends).id === world.id) ends = after(ends, 1);
  make('b', '', until).textContent = world.name; until.append(' '); make('span', '', until).textContent = `until ${after(ends, -1).toLocaleDateString('en', { month: 'long', day: 'numeric' })}`;
  const sea = make('div', 'sea'); toy.prepend(sea); sea.style.setProperty('--sea', world.town?.sea || world.day[1]); sea.style.setProperty('--sea2', world.night[1]);

  // MARK: Coming and going

  isle = new Isle(0); mid.insertBefore(isle.el, pips);
  new ResizeObserver(() => { U = mid.getBoundingClientRect().width || U; tall = parseFloat(getComputedStyle(pips).getPropertyValue('--d')) || 1.12; tag.half = tag.el.offsetWidth / 2 / U; tag.tall = tag.el.offsetHeight / U; tag.room = toy.clientWidth / 2 / U; sitAt(where); stir(); }).observe(mid); sitAt(first);
  const soon = new IntersectionObserver(all => { if (!all.some(e => e.isIntersecting)) return; soon.disconnect(); near = true; choose(kind); if (ground) soil(); }, { rootMargin: '500px' }); soon.observe(toy);
  new IntersectionObserver(all => {
    seen = all.at(-1).isIntersecting; el.classList.toggle('off', !seen); toy.classList.toggle('live', seen);
    if (seen) { stir(); if (floats) wake(floats); return; } down = null; land(); if (phase === 'evening') hurry();
  }).observe(toy);
  // Now and then he hops while he waits, and his plot goes down with him. Left alone for long, he nods off.
  setInterval(() => {
    if (!seen || pip.hidden || document.hidden || still.matches || hold || phase !== 'ready' || roll || pip.mood === 'rest') return; const quiet = performance.now() - stirred;
    if (quiet > 26000) { pip.face('rest'); pip.look(0, .5); } else if (quiet > 3500) { pip.hop(.14); setTimeout(() => { if (phase === 'ready' && !roll) { isle.plots[where].v += 2; stir(); } }, 470); }
  }, 5200);
}
