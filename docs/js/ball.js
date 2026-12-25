// Pip is a real ball here: he has an orientation, rolls over the page as if it were a table, and always comes back up facing you.
// The body never turns, because the light on it doesn't. Only what is painted on him (eyes, glasses, bow) moves round, and hats ride on top.
import art from './art.js';

export const still = matchMedia('(prefers-reduced-motion: reduce)');
export const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
export const mix = (a, b, k) => a + (b - a) * k;
export const smooth = (v, a = 0, b = 1) => { const k = clamp((v - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };

// Turning: x is right, y is down, z is towards you. A turn is a vector, its length the angle.
const cross = (w, p) => [w[1] * p[2] - w[2] * p[1], w[2] * p[0] - w[0] * p[2], w[0] * p[1] - w[1] * p[0]];
export const times = (A, B) => A.map((_, i) => B[0].map((_, j) => A[i][0] * B[0][j] + A[i][1] * B[1][j] + A[i][2] * B[2][j]));
const on = (M, p) => M.map(r => r[0] * p[0] + r[1] * p[1] + r[2] * p[2]);
export const upright = () => [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
export function turning(w) {
  const a = Math.hypot(...w);
  if (a < 1e-9) return upright();
  const u = w.map(v => v / a), c = Math.cos(a), s = Math.sin(a), col = p => { const d = u[0] * p[0] + u[1] * p[1] + u[2] * p[2], x = cross(u, p); return p.map((v, i) => v * c + x[i] * s + u[i] * d * (1 - c)); };
  const [x, y, z] = [col([1, 0, 0]), col([0, 1, 0]), col([0, 0, 1])];
  return [0, 1, 2].map(i => [x[i], y[i], z[i]]);
}
/// The turn that takes A to B.
export function between(A, B) {
  const T = times(B, [0, 1, 2].map(i => [A[0][i], A[1][i], A[2][i]]));
  const w = [T[2][1] - T[1][2], T[0][2] - T[2][0], T[1][0] - T[0][1]], s = Math.hypot(...w) / 2, c = (T[0][0] + T[1][1] + T[2][2] - 1) / 2, a = Math.atan2(s, c);
  return s < 1e-6 ? (c < 0 ? [Math.PI, 0, 0] : [0, 0, 0]) : w.map(v => v / (2 * s) * a);
}

// One clock for every ball. It stops when nothing moves.
const awake = new Set(); let frame = 0, last = 0;
function run(now) {
  const dt = clamp((now - last) / 1000, 0, .05); last = now;
  for (const b of awake) if (b.step(dt) === false) awake.delete(b);
  frame = awake.size ? requestAnimationFrame(run) : 0;
}
export function wake(b) { awake.add(b); if (!frame) { last = performance.now(); frame = requestAnimationFrame(run); } }

const [EX, EY, EW] = art.eye;
const paint = (x, y) => { const z = Math.sqrt(Math.max(.05, 1 - x * x - y * y)); return { n: [x, y, z], x: [1, 0, -x / z], y: [0, 1, -y / z] }; };
const src = n => new URL(`../img/pip/${n}.webp`, import.meta.url).href;
// Where a thing goes. What isn't here is painted on him and turns with him. Things on his back lie behind the body, and a friend stands beside him and stays put.
const places = {
  back: ['cape', 'wings', 'backpack', 'jetpack'], around: ['scarf'],
  hat: ['bunny', 'crown', 'grad', 'party', 'santa', 'straw', 'tophat', 'witch', 'earmuffs', 'rainhat', 'flowercrown', 'aviator', 'ranger', 'helmet', 'apple', 'shroom', 'conductor'], beside: ['lollipop'],
};
const order = ['back', 'around', 'painted', 'hat', 'beside'], place = n => order.find(p => places[p]?.includes(n)) || 'painted';
export const isHat = n => place(n) === 'hat';
/// Whether it stands up so far that he needs more room above him.
export const isTall = n => art.wear[n]?.[1] < -1.16;

export class Ball {
  constructor({ mood = 'happy', tone = 'coral', wear = [], label } = {}) {
    const make = (tag, name, to) => { const e = document.createElement(tag); e.className = name; to.append(e); return e; };
    this.el = document.createElement('div'); this.el.className = 'ball';
    if (label) { this.el.setAttribute('role', 'img'); this.el.setAttribute('aria-label', label); } else this.el.setAttribute('aria-hidden', 'true');
    this.ground = make('i', 'ground', this.el);
    this.form = make('div', 'form', this.el);
    this.body = make('img', 'body', this.form); this.body.alt = ''; this.body.draggable = false;
    this.eyes = [-1, 1].map(side => { const e = make('i', 'eye', this.form); e.at = paint(side * EX, EY); e.style.backgroundImage = `url(${src('eyes')})`; e.style.backgroundPositionY = side < 0 ? '0' : '100%'; return e; });
    this.worn = [];
    this.M = upright(); this.w = [0, 0, 0];          // how he is turned, and how fast he is turning
    this.gaze = [0, 0]; this.goal = [0, 0];          // where he looks, -1 to 1 each way
    this.x = this.y = this.vx = this.vy = 0;         // how far from home, in pixels
    this.flat = this.vflat = this.along = 0;         // squashed
    this.up = 0; this.lid = 1; this.low = 1; this.hat = { up: 0, v: 0 };
    this.nextBlink = 2 + Math.random() * 3; this.r = 50; this.act = null; this.rides = false; this.tied = 1;
    this.face(mood); this.dress({ tone, wear });
    new ResizeObserver(([e]) => { this.r = e.contentRect.width / 2 || this.r; this.draw(); }).observe(this.el);
  }

  face(mood) {
    if (mood === this.mood) return; this.mood = mood;
    const i = art.moods.indexOf(mood);
    for (const e of this.eyes) e.style.backgroundPositionX = `${i / (art.moods.length - 1) * 100}%`;
  }
  /// `pop` drops the new things on with a bounce.
  dress({ tone = this.tone, wear = this.wear }, pop = false) {
    if (tone !== this.tone) { this.tone = tone; this.body.src = src('body-' + tone); }
    if (this.wear && wear.join() === this.wear.join()) return;
    const had = this.wear || []; this.wear = [...wear];
    this.low = wear.includes('scarf') ? .12 : 1; if (this.goal[1] > this.low) this.goal[1] = this.low; // it comes up nearly to his eyes
    this.worn.forEach(w => w.el.remove());
    this.worn = wear.filter(n => art.wear[n]).sort((a, b) => order.indexOf(place(a)) - order.indexOf(place(b))).map(name => {
      const kind = place(name), [x, top, w, h] = art.wear[name], y = kind === 'beside' ? Math.min(top, .97 - h) : top, el = document.createElement('img'); // a friend stands on what he stands on
      el.className = 'wear'; el.alt = ''; el.draggable = false; el.src = src('wear-' + name);
      el.style.cssText = `left:${50 + x * 50}%;top:${50 + y * 50}%;width:${w * 50}%`;
      if (kind === 'back') this.body.before(el); else this.form.append(el);
      return { name, el, x, y, w, h, kind, at: paint(clamp(x + w / 2, -.95, .95), clamp(y + h / 2, -.9, .88)) };
    });
    if (pop && !still.matches && wear.some(n => !had.includes(n))) { this.hat.up = .9; this.hat.v = 0; this.vflat -= 5; }
    this.draw(); wake(this);
  }

  // MARK: What he does

  /// -1 to 1 each way. He looks at things with his whole face.
  look(x, y) { this.goal = [clamp(x, -1, 1), clamp(y, -1, this.low)]; wake(this); }
  /// A push from the side. He can't be knocked over.
  rock(push = .3) { if (still.matches) return; this.w[2] += push * 15; this.vx += push * 120; wake(this); }
  /// Pushed anywhere, as a tap at that point would. `px` and `py` run from -1 to 1 over him.
  poke(px, py) { if (still.matches) return; this.w[1] -= px * 9; this.w[0] += py * 9; this.w[2] -= px * 3; this.vflat -= 5; this.along = 90; wake(this); }
  squash(much, angle = 90) { if (still.matches) return; this.vflat -= Math.min(much, 14); this.along = angle; wake(this); }
  hop(high = .5) { if (still.matches) return; this.act = { t: 0, long: .5, do: (k) => { this.up = high * 4 * k * (1 - k); }, end: () => { this.up = 0; this.squash(6); } }; wake(this); }
  /// Once round, like the hand of a clock. Only for something finished.
  lap(high = .5) {
    if (still.matches) return;
    this.act = { t: 0, long: .95, do: k => {
      const wind = .17, a = k < wind ? -.2 * Math.sin(k / wind * Math.PI / 2) : -.2 + smooth(k, wind, 1) * (2 * Math.PI + .2), air = clamp((k - wind) / (1 - wind), 0, 1);
      this.M = turning([0, 0, a]); this.up = high * 4 * air * (1 - air); this.w = [0, 0, k > .9 ? 5 : 0];
    }, end: () => { this.up = 0; this.M = upright(); this.squash(7); } }; wake(this);
  }
  /// Rolls over the page by this much, all at once.
  roll(dx, dy) { this.M = times(turning([-dy / this.r, dx / this.r, 0]), this.M); }

  // MARK: Every frame

  step(dt) {
    if (this.act) { const a = this.act; a.t += dt; a.do(Math.min(a.t / a.long, 1)); if (a.t >= a.long) { this.act = null; a.end?.(); } }
    if (this.move) this.move(dt);                    // someone has hold of him: see grab()
    if (!this.act && !this.rides) {
      const want = turning([-this.gaze[1] * .42, this.gaze[0] * .55, this.gaze[0] * .05]), e = between(this.M, want), pull = 150 * this.tied, drag = 7 + 9 * (1 - this.tied) * 0;
      for (let i = 0; i < 3; i++) this.w[i] += (e[i] * pull - this.w[i] * drag) * dt;
      this.M = times(turning(this.w.map(v => v * dt)), this.M);
    }
    for (let i = 0; i < 2; i++) this.gaze[i] += (this.goal[i] - this.gaze[i]) * Math.min(1, dt * 9);
    this.vflat += (-this.flat * 620 - this.vflat * 15) * dt; this.flat += this.vflat * dt;
    // The hat is thrown up when he goes over, and lands when he is up again.
    const top = on(this.M, [0, -1, 0]), over = smooth(Math.acos(clamp(-top[1], -1, 1)), .55, 1.25);
    this.over = over; const h = this.hat, want = over * .55;
    h.v += ((want - h.up) * (want > h.up ? 260 : 150) - h.v * 11) * dt; h.up += h.v * dt; if (h.up < 0) { h.up = 0; h.v *= -.35; }
    if (!still.matches) { this.nextBlink -= dt; if (this.nextBlink < 0) { this.lid = 1 - Math.sin(clamp(-this.nextBlink / .16, 0, 1) * Math.PI) * .92; if (this.nextBlink < -.16) { this.lid = 1; this.nextBlink = 2.4 + Math.random() * 4; } } }
    this.draw();
    const calm = Math.hypot(...this.w) < .02 && Math.abs(this.flat) < .002 && Math.abs(this.vflat) < .02 && h.up < .002 && Math.abs(h.v) < .02 && Math.hypot(this.goal[0] - this.gaze[0], this.goal[1] - this.gaze[1]) < .004;
    if (calm && !this.act && !this.move && this.lid === 1) { clearTimeout(this.nap); this.nap = setTimeout(() => { if (this.el.isConnected && !this.hidden) { this.nextBlink = 0; wake(this); } }, 2400 + Math.random() * 4000); return false; }
  }

  draw() {
    const { M, r } = this, open = ['happy', 'work', 'wait', 'wow'].includes(this.mood) ? this.lid : 1;
    const put = (el, at, squeeze = 1) => {
      const n = on(M, at.n), a = on(M, at.x), b = on(M, at.y), show = smooth(n[2], .02, .22);
      el.style.opacity = show;
      if (show) el.style.transform = `translate(${(n[0] - at.n[0]) * r}px,${(n[1] - at.n[1]) * r}px) matrix(${a[0]},${a[1]},${b[0] * squeeze},${b[1] * squeeze},0,0)`;
    };
    this.eyes.forEach(e => put(e, e.at, open));
    const top = on(M, [0, -1, 0]), tilt = clamp(Math.atan2(top[0], Math.max(.2, -top[1])), -.6, .6);
    for (const w of this.worn) {
      if (w.kind === 'painted') { put(w.el, w.at); continue; }
      if (w.kind === 'beside') { w.el.style.opacity = 1 - (this.over || 0); continue; }
      const k = 1 - (this.over || 0) * .75, lift = w.kind === 'hat' ? this.hat.up : 0;
      // About the middle of the ball, not of the hat.
      w.el.style.transformOrigin = `${-w.x / w.w * 100}% ${-w.y / w.h * 100}%`;
      w.el.style.transform = `translateY(${(clamp(top[1] + 1, 0, .4) * .5 - lift) * r}px) rotate(${tilt * k * (w.kind === 'hat' ? 1 : .35)}rad)`;
    }
    const s = 1 + clamp(this.flat, -.3, .22), a = this.along;
    this.form.style.transform = `translateY(${-this.up * r * 2}px)` + (Math.abs(s - 1) > .001 ? ` rotate(${a}deg) scale(${s},${1 / s}) rotate(${-a}deg)` : '');
    this.ground.style.transform = `scale(${1 - this.up * .35})`; this.ground.style.opacity = 1 - this.up * .5;
    this.el.style.translate = this.x || this.y ? `${this.x}px ${this.y}px` : 'none';
  }
}

/// Lets you pick him up, throw him and tap him. `area` gives the walls as { left, top, right, bottom } on the page's own screen, `mood` his face when left alone.
export function grab(ball, { area, mood = () => 'happy', tapped, moved } = {}) {
  const el = ball.el; let held = null, free = 0, taps = 0, at = 0, later = 0;
  el.classList.add('grab');
  const walls = () => { const b = el.getBoundingClientRect(), a = area(); return { l: a.left - (b.left - ball.x), t: a.top - (b.top - ball.y), r: a.right - (b.right - ball.x), b: a.bottom - (b.bottom - ball.y) }; };
  let box;
  ball.move = null;
  const move = dt => {
    for (let left = dt; left > 0; left -= .005) {
      const d = Math.min(left, .005);
      if (held) { ball.vx += ((held.x - ball.x) * 700 - ball.vx * 38) * d; ball.vy += ((held.y - ball.y) * 700 - ball.vy * 38) * d; }
      else if (free > 0) {
        free -= d; const v = Math.hypot(ball.vx, ball.vy), slow = Math.exp(-1.15 * d) * Math.max(0, 1 - 90 * d / (v || 1)); ball.vx *= slow; ball.vy *= slow;
        const hit = (over, angle, speed) => { if (over) ball.squash(speed / 110, angle); };
        if (ball.x < box.l && ball.vx < 0 || ball.x > box.r && ball.vx > 0) { hit(true, 0, Math.abs(ball.vx)); ball.vx *= -.78; }
        if (ball.y < box.t && ball.vy < 0 || ball.y > box.b && ball.vy > 0) { hit(true, 90, Math.abs(ball.vy)); ball.vy *= -.78; }
        if (v < 150) free = 0;
      } else { ball.vx += (-ball.x * 42 - ball.vx * 10.5) * d; ball.vy += (-ball.y * 42 - ball.vy * 10.5) * d; }
      const dx = ball.vx * d, dy = ball.vy * d; ball.x += dx; ball.y += dy;
      ball.roll(dx, dy);
    }
    const speed = Math.hypot(ball.vx, ball.vy), out = Math.hypot(ball.x, ball.y);
    ball.rides = speed > 60; if (ball.rides) ball.w = [-ball.vy / ball.r * .5, ball.vx / ball.r * .5, 0];
    if (!held && free <= 0) ball.face('cheer');
    moved?.(ball);
    if (!held && free <= 0 && speed < 5 && out < .5) { ball.x = ball.y = ball.vx = ball.vy = 0; ball.rides = false; ball.move = null; ball.face(mood()); }
  };
  const go = () => { if (!ball.move) { ball.move = move; } wake(ball); };
  el.addEventListener('pointerdown', e => {
    if (e.button || ball.busy) return; el.setPointerCapture(e.pointerId); box = walls();
    held = null; el.down = { id: e.pointerId, x: e.clientX - ball.x, y: e.clientY - ball.y, far: false };
  });
  el.addEventListener('pointermove', e => {
    const d = el.down; if (!d || d.id !== e.pointerId || still.matches) return;
    const x = e.clientX - d.x, y = e.clientY - d.y;
    if (!d.far && Math.hypot(x - ball.x, y - ball.y) < 6) return;
    d.far = true; held = { x, y }; ball.face('wow'); go();
  });
  const drop = e => {
    const d = el.down; if (!d || d.id !== e.pointerId) return; el.down = null; held = null;
    if (d.far) { free = Math.hypot(ball.vx, ball.vy) > 500 ? 5 : 0; taps = 0; return; }
    if (e.type !== 'pointerup') return;
    const b = el.getBoundingClientRect(), px = clamp((e.clientX - b.x) / b.width * 2 - 1, -1, 1), py = clamp((e.clientY - b.y) / b.height * 2 - 1, -1, 1);
    taps = e.timeStamp - at < 450 ? taps + 1 : 1; at = e.timeStamp;
    if (tapped?.(taps) === false) return;
    if (taps % 3) { ball.face('happy'); ball.poke(px, py); } else { ball.face('cheer'); ball.lap(); }
    clearTimeout(later); later = setTimeout(() => { if (!ball.move) ball.face(mood()); }, 1400);
  };
  el.addEventListener('pointerup', drop); el.addEventListener('pointercancel', drop);
}
