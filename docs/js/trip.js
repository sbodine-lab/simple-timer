// There is one Pip on the page. He sits in one section, and when you scroll on he rolls down to the next one.
// Every section has a seat and its own ball standing in it; only one of them, or the one on the way, is ever shown.
import { Ball, between, clamp, mix, smooth, still, times, turning, upright, wake } from './ball.js';

const layer = document.querySelector('#trip'), seats = [];
const pip = new Ball(); pip.rides = true; layer.append(pip.el);
let k = 0, leg = 0, drawn = -1, showing = null;
// Stop halfway and he turns to face you. `extra` is how far he turned for that; it is used up on the rest of the way.
let spot = null, stopped = 0, idle = 0, faced = false, extra = [0, 0, 0], from = 0, past = 0, round = upright();

/// `ball` stands in `el`. `arrive` and `leave` are told when he gets there and goes. `rest` must put him back in his seat at once.
/// `unseen`: he doesn't roll there. He is there when you come, and it is too far to see both places at once.
export function seat(el, ball, { arrive, leave, rest, high = .34, low = .6, unseen = false } = {}) { seats.push({ el, ball, arrive, leave, rest, high, low, unseen, at: null, legs: null }); }

function where(el) { const b = el.getBoundingClientRect(); return { x: b.left + scrollX + b.width / 2, y: b.top + scrollY + b.height / 2, d: b.width }; }
export function measure() {
  for (const s of seats) s.at = where(s.el);
  // On his way he goes round the heading above the next seat, on the side with more room, and turns in below it. Where it is tight he makes himself small.
  const wide = document.documentElement.clientWidth, hat = document.body.classList.contains('hatted') ? .95 : .58;
  seats.forEach((b, i) => {
    const a = seats[i - 1], h = b.el.closest('section')?.querySelector('h2'); b.legs = null; if (!a || b.unseen) return;
    const range = document.createRange(), dots = [[a.at.x, a.at.y]]; let size = null;
    if (h) {
      range.selectNodeContents(h); const w = range.getBoundingClientRect(), top = w.top + scrollY, foot = w.bottom + scrollY, right = wide - w.right > w.left, room = right ? wide - w.right : w.left, most = Math.max(a.at.d, b.at.d);
      size = Math.min(most * .8, room - 16);
      if ((top + foot) / 2 > a.at.y && foot < b.at.y && size > 44) { const x = right ? w.right + Math.min(room / 2, size / 2 + 26) : w.left - Math.min(room / 2, size / 2 + 26); dots.push([x, Math.max(a.at.y + 1, top - size * .6)], [x, Math.min(b.at.y, Math.max(top, foot + b.at.d * hat))]); } else size = null;
    }
    if (dots.length < 3) return;
    dots.push([b.at.x, b.at.y]); const far = [0]; for (let n = 1; n < dots.length; n++) far.push(far[n - 1] + Math.hypot(dots[n][0] - dots[n - 1][0], dots[n][1] - dots[n - 1][1]));
    b.legs = { dots, far, size };
  });
  drawn = -1; follow();
}
/// Where he is on the way to `b`, and how big: `t` from 0 to 1.
function way(i, t) {
  const a = seats[i].at, b = seats[i + 1].at, l = seats[i + 1].legs, e = smooth(t), small = 1 - Math.sin(Math.PI * e) * (innerWidth < 761 ? .46 : .22), d = mix(a.d, b.d, e) * small;
  if (!l) return { x: mix(a.x, b.x, e) + Math.sin(Math.PI * e) * Math.min(90, innerWidth * .06) * (i % 2 ? -1 : 1), y: mix(a.y, b.y, e), d };
  const { dots, far, size } = l, all = far[3], s = e * all, soft = Math.min(130, s, all - s);
  const at = q => { let n = 1; while (n < 3 && q > far[n]) n++; const k = clamp((q - far[n - 1]) / (far[n] - far[n - 1] || 1), 0, 1); return [mix(dots[n - 1][0], dots[n][0], k), mix(dots[n - 1][1], dots[n][1], k)]; };
  let x = 0, y = 0; for (let n = -3; n <= 3; n++) { const p = at(s + soft * n / 3); x += p[0] / 7; y += p[1] / 7; } // no sharp corners
  const by = s < far[1] ? smooth(s / far[1]) : s < far[2] ? 1 : 1 - smooth((s - far[2]) / (all - far[2] || 1));
  return { x, y, d: mix(d, Math.min(d, size), by), s, l };
}

/// How far along the way he is: a whole number is a seat.
function aim() {
  const h = innerHeight;
  for (let i = 0; i < seats.length - 1; i++) {
    const a = seats[i], b = seats[i + 1]; if (b.unseen) { if (scrollY < (a.at.y + a.at.d + b.at.y - b.at.d - h) / 2) return i; continue; }
    const from = a.at.y - a.high * h, to = Math.max(from + 60, b.at.y - b.low * h);
    if (scrollY <= from) return i;
    if (scrollY < to) return i + (scrollY - from) / (to - from);
  }
  return seats.length - 1;
}
function show(i) {
  if (i !== null) { extra = [0, 0, 0]; faced = false; }
  if (showing === i) return;
  const was = seats[showing], is = seats[i];
  if (was) { was.rest?.(); was.leave?.(); }
  showing = i;
  seats.forEach((s, n) => { s.ball.hidden = n !== i; s.ball.el.style.visibility = n === i ? '' : 'hidden'; });
  pip.hidden = !!is; layer.style.visibility = is ? 'hidden' : '';
  if (is) { is.ball.dress({ tone: pip.tone, wear: pip.wear }); wake(is.ball); is.arrive?.(); }
}
const mover = {
  step(dt) {
    const want = spot ?? aim();
    k = still.matches ? Math.round(want) : Math.abs(want - k) > 1.5 || seats[Math.floor(Math.min(k, want)) + 1]?.unseen ? want : k + (want - k) * (1 - Math.exp(-dt * (spot === null ? 11 : 5)));
    if (Math.abs(want - k) < .0015) k = want;
    place();
    if (k !== want) return;
    clearTimeout(idle); idle = setTimeout(() => { if (showing !== null || k !== (spot ?? aim())) return; if (spot === null && (spot = clear()) !== null) { stopped = scrollY; return wake(mover); } faced = true; pip.rides = false; pip.w = [0, 0, 0]; pip.face('happy'); wake(pip); }, 260);
    return false;
  },
};
function place() {
  if (k === drawn || !seats.length) return; drawn = k;
  if (seats.length < 2) return show(0);
  leg = clamp(Math.floor(k), 0, seats.length - 2); const t = k - leg;
  if (t < .002) return show(leg);
  if (t > .998) return show(leg + 1);
  show(null);
  const a = seats[leg].at, b = seats[leg + 1].at, { x, y, d, s, l } = way(leg, t), e = smooth(t);
  // He goes round a whole number of times, so that he gets there facing you.
  const rolled = (dx, dy, k, least) => { const far = Math.hypot(dx, dy) || 1, n = Math.max(least, Math.round(far / (Math.PI * (a.d + b.d) / 2 * .85))), angle = k * n * 2 * Math.PI; return turning([-dy / far * angle, dx / far * angle, 0]); };
  pip.el.style.width = `${d}px`; pip.r = d / 2; pip.el.style.transform = `translate(${x - d / 2}px,${y - d / 2}px)`;
  if (faced) { faced = false; pip.rides = true; extra = between(upright(), times([0, 1, 2].map(i => round.map(r => r[i])), pip.M)); from = past; }
  if (l) { const [p, , q, r] = l.dots; round = times(rolled(r[0] - q[0], r[1] - q[1], clamp((s - l.far[2]) / (l.far[3] - l.far[2] || 1), 0, 1), 0), rolled(q[0] - p[0], q[1] - p[1], clamp(s / l.far[2], 0, 1), 1)); } else round = rolled(b.x - a.x, b.y - a.y, e, 1);
  past = t;
  const rest = t >= from ? (1 - t) / (1 - from || 1) : t / (from || 1);
  pip.M = times(round, turning(extra.map(v => v * rest)));
  pip.face(t > .8 ? 'happy' : 'wow'); wake(pip);
}
/// The nearest place on his way where he isn't in front of anything you might want to read or press. Null if he is fine where he is.
function clear() {
  const t = k - leg, a = seats[leg].el.closest('section'), b = seats[leg + 1].el.closest('section'), things = new Set([a, b].flatMap(s => [...s.querySelectorAll('button, a, label, input, h2, h3, p, .dock, .table')])), rects = [];
  const words = document.createRange(), hat = document.body.classList.contains('hatted') ? .34 : 0;
  for (const e of things) { if (e.closest('.ball, .hidden') || e.inert || getComputedStyle(e).visibility === 'hidden') continue; if (e.matches('h2, h3, p')) words.selectNodeContents(e); const r = (e.matches('h2, h3, p') ? words : e).getBoundingClientRect(); if (r.width && r.bottom > -200 && r.top < innerHeight + 200) rects.push(r); }
  const free = q => { const { x, y, d } = way(leg, q), r = d / 2 + 4, cx = x - scrollX, cy = y - scrollY; return cy > r && cy < innerHeight - r && !rects.some(o => Math.hypot(cx - clamp(cx, o.left, o.right), Math.max(0, cy - r * hat * 2 - o.bottom, o.top - cy)) < r); };
  const seen = s => { const y = s.at.y - scrollY; return y > s.at.d * .4 && y < innerHeight - s.at.d * .4; };
  if (free(t)) return null; let best = null; const take = q => { if (best === null || Math.abs(q - t) < Math.abs(best - t)) best = q; };
  if (seen(seats[leg])) take(0); if (seen(seats[leg + 1])) take(1); for (let q = .02; q < 1; q += .02) if (free(q)) take(q);
  return best === null ? null : leg + best;
}
export function follow() { if (seats.length && seats[0].at) wake(mover); }
/// A nudge of the page doesn't move him again, a real scroll does.
function scrolled() { if (spot !== null && Math.abs(scrollY - stopped) > innerHeight * .08) spot = null; follow(); }
/// What he has on, wherever he is.
export function dressed(what, pop) { pip.dress(what); const s = seats[showing]; if (s) s.ball.dress(what, pop); }
export const outfit = () => ({ tone: pip.tone, wear: [...pip.wear] });

export function depart() {
  if (!seats.length) return;
  measure();
  addEventListener('scroll', scrolled, { passive: true });
  new ResizeObserver(measure).observe(document.body); addEventListener('resize', measure);
  k = Math.round(aim()); place();
}
