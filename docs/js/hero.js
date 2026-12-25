// The first screen: Pip on top of a working timer. Start it, scroll on, and it comes along in the corner, as it floats over your windows on a Mac.
import { Ball, grab, clamp, mix, smooth, still } from './ball.js';
import { Clock } from './clock.js';
import { read, clock } from './time.js';

export default function (el, page) {
  const $ = s => el.querySelector(s), form = $('.clock'), field = $('#time'), run = $('.run'), hint = $('.hint'), title = document.title;
  const seat = $('.seat'), pip = new Ball({ mood: 'hello', label: 'Pip, a round coral ball with two white eyes' });
  let state = 'idle', aim = '', total = 0, end = 0, held = 0, tick = 0, theme = 'classic';

  // MARK: Pip
  const mood = () => ({ idle: 'hello', on: held ? 'wait' : 'work', up: 'happy' }[state]);
  seat.append(pip.el);
  let joke = 0, quiet;
  const replies = ['HEE HEE. Again!', 'One more and I might explode.', 'WHEEEEE! Still in one piece!', 'I can fit a whole marching band in the attic.', 'They’re ducks. They brought their own drums.'];
  function tickle(taps) {
    if (state !== 'idle' || hint.textContent === hint.dataset.help) return;
    hint.textContent = replies[taps % 3 === 0 ? 2 : joke % replies.length];
    joke = taps % 3 === 0 ? 3 : joke + 1;
    clearTimeout(quiet);
    quiet = setTimeout(() => { if (state === 'idle') say(); }, 3800);
  }
  grab(pip, { area: () => el.getBoundingClientRect(), mood, tapped: tickle });
  pip.el.tabIndex = 0;
  pip.el.setAttribute('role', 'button');
  pip.el.setAttribute('aria-label', 'Tickle Pip');
  pip.el.addEventListener('keydown', e => {
    if ((e.key === 'Enter' || e.key === ' ') && !e.repeat) {
      e.preventDefault();
      tickle(1);
      if (!still.matches) pip.hop(.24);
    }
  });
  page.seat(seat, pip, { high: .24, arrive: () => pip.face(mood()), rest: () => { pip.x = pip.y = pip.vx = pip.vy = 0; pip.move = null; pip.rides = false; pip.look(0, 0); wakeUp(true); } });
  if (matchMedia('(hover: hover)').matches && !still.matches) addEventListener('pointermove', e => {
    if (pip.hidden || dozing) return; const b = pip.el.getBoundingClientRect();
    pip.look((e.clientX - b.x - b.width / 2) / innerWidth * 2, (e.clientY - b.y - b.height / 2) / innerHeight * 1.2 - .05);
  }, { passive: true });

  // Left alone he nods off, and on waking looks away as if nothing happened.
  let stirred = performance.now(), dozing = false;
  setInterval(() => { if (!dozing && !still.matches && state === 'idle' && !pip.hidden && !pip.move && !document.hidden && performance.now() - stirred > 40000) { dozing = true; pip.face('rest'); pip.look(0, .4); } }, 1000);
  function wakeUp(quick) {
    stirred = performance.now(); if (!dozing) return; dozing = false;
    if (quick) return pip.face(mood());
    pip.face('wow'); pip.hop(.12); setTimeout(() => { pip.face('happy'); pip.look(1, -.6); }, 600); setTimeout(() => { pip.look(0, 0); pip.face(mood()); }, 1700);
  }
  for (const what of ['pointermove', 'pointerdown', 'keydown', 'scroll']) addEventListener(what, () => wakeUp(), { passive: true });

  // MARK: The timer
  const big = new Clock({ wide: 340, part: 1, text: '' }); form.prepend(big.el);
  const mini = new Clock({ text: '', part: 1 }), float = document.createElement('button');
  float.type = 'button'; float.id = 'float'; float.append(mini.el); document.body.append(float);

  const left = () => held || Math.max(0, (end - Date.now()) / 1000);
  const words = s => s > 60 ? s >= 3600 ? `${Math.floor(Math.ceil(s / 60) / 60)}h ${Math.ceil(s / 60) % 60}m` : `${Math.ceil(s / 60)} min` : clock(Math.ceil(s));
  function show(next) {
    clearTimeout(quiet); pip.el.tabIndex = next === 'idle' ? 0 : -1;
    state = next; form.dataset.state = next; field.inert = $('.go').inert = next !== 'idle'; run.inert = next === 'idle';
    big.set({ over: next === 'up', theme }); mini.set({ over: next === 'up', theme });
  }
  function draw() {
    const s = left(); if (s <= 0) return finish();
    const now = { part: s / total, text: words(s) }; big.set(now); mini.set(now); page.mine = { ...now, aim }; page.started?.(page.mine); $('.left').textContent = now.text;
    if (total > 60 && s <= 60 && !held && pip.mood === 'work') pip.face('wow'); // the last minute is worth watching
    if (!document.hidden) document.title = `${now.text} · Pip the Timer`;
    label();
  }
  const headline = $('.your-part');
  const parts = { breathe: 'You breathe.', stretch: 'You stretch.', 'write a letter': 'You write.' };
  function start(seconds, what = '') {
    total = seconds; end = Date.now() + seconds * 1000; held = 0; aim = what.trim(); aim = aim && aim[0].toUpperCase() + aim.slice(1);
    headline.textContent = Object.hasOwn(parts, what) ? parts[what] : 'You start.';
    big.set({ aim }); mini.set({ aim }); hint.style.minHeight = hint.offsetHeight + 'px'; hint.textContent = hint.dataset.on; // nothing under it moves
     keys(); show('on');
    // He jumps, and the timer takes the landing.
    pip.face('cheer'); pip.look(0, 0); pip.hop(.42); if (!still.matches) form.animate([{ transform: 'none' }, { transform: 'translateY(9px) scale(1.012,.95)', offset: .3 }, { transform: 'translateY(-3px)', offset: .65 }, { transform: 'none' }], { duration: 420, delay: 480, easing: 'ease-out' });
    setTimeout(() => { if (pip.move || state !== 'on') return; pip.face('work'); pip.look(0, .55); }, 1150);
    pour(); clearInterval(tick); tick = setInterval(draw, 250); $('.pause').focus({ preventScroll: true });
  }
  /// The color runs in from the left, and then it starts to go.
  function pour() {
    if (still.matches) return draw();
    const t0 = performance.now(), full = left() / total; draw();
    (function go(now) { const k = clamp((now - t0) / 520, 0, 1), e = 1 - (1 - k) ** 3; if (state !== 'on') return; big.set({ part: full * e }); if (k < 1) requestAnimationFrame(go); })(t0);
  }
  function finish() {
    clearInterval(tick); show('up'); hint.textContent = aim === 'Breathe' ? 'Pffffffffff. That felt good.' : 'Victory lap! Can I do another one?'; const now = { text: 'Time’s up', part: 0 }; big.set(now); mini.set(now); $('.left').textContent = document.title = now.text;
    page.mine = null; page.started?.(null); keys(); if (!pip.hidden) { pip.face('cheer'); pip.lap(); setTimeout(() => pip.face(mood()), 2200); } label();
  }
  /// `here`: from the corner, so the page stays where it is.
  function reset(here = false) { clearInterval(tick); held = 0; page.mine = null; page.started?.(null); show('idle'); headline.textContent = 'You write.'; field.value = ''; document.title = title; big.set({ text: '', aim: '', part: 1 }); pip.face('hello'); say(); fly(); if (here !== true) field.focus({ preventScroll: true }); }
  function pause() { if (state !== 'on') return; if (held) { end = Date.now() + held * 1000; held = 0; tick = setInterval(draw, 250); } else { held = left(); clearInterval(tick); } hint.textContent = held ? 'I’ll save your spot.' : hint.dataset.on; keys(); draw(); if (!pip.move) pip.face(mood()); }
  function keys() { $('.pause').hidden = state === 'up'; $('.pause').setAttribute('aria-label', held ? 'Resume' : 'Pause'); $('.pause').classList.toggle('held', !!held); $('.end').setAttribute('aria-label', state === 'up' ? 'Done' : 'End'); }
  const say = () => { hint.textContent = hint.dataset.idle; };

  form.addEventListener('submit', e => {
    e.preventDefault(); if (state !== 'idle') return; const got = read(field.value || field.placeholder);
    if (got) start(got.seconds, got.aim); else { clearTimeout(quiet); hint.textContent = hint.dataset.help; pip.face('wow'); pip.rock(.25); field.focus(); }
  });
  field.addEventListener('focus', () => { if (state === 'idle') { pip.face('happy'); pip.look(-.2, .5); } });
  field.addEventListener('input', () => { clearTimeout(quiet); if (hint.textContent !== hint.dataset.idle) say(); pip.look(clamp(field.value.length / 14 - .7, -.7, .7), .5); });
  field.addEventListener('blur', () => { pip.look(0, 0); if (!pip.move && state === 'idle') pip.face('hello'); });
  $('.pause').addEventListener('click', pause); $('.end').addEventListener('click', reset);
  for (const button of el.querySelectorAll('[data-time]')) {
    button.addEventListener('click', () => {
      if (state !== 'idle') return;
      field.value = button.dataset.time;
      form.requestSubmit();
    });
  }
  // Go to another tab and he notices.
  document.addEventListener('visibilitychange', () => {
    if (state !== 'on' || held) return; if (document.hidden) { document.title = 'I’ve got the clock.'; return; }
    draw(); if (state === 'on' && !pip.hidden) { pip.face('doubt'); setTimeout(() => state === 'on' && !pip.move && pip.face('work'), 1600); }
  });

  // MARK: Coming along
  function fly() {
    const at = form.getBoundingClientRect(), h = innerHeight, go = clamp((h * .1 - at.top) / (h * .34), 0, 1), on = go > 0 && state !== 'idle';
    form.style.opacity = on ? 0 : ''; form.style.pointerEvents = on ? 'none' : ''; // still there for the keyboard, which scrolls back to it
     float.style.visibility = on ? 'visible' : 'hidden'; if (!on) return;
    const w = float.offsetWidth, tall = w * 96 / 230, room = innerWidth > 760 ? 26 : 14, e = smooth(go), toX = document.documentElement.clientWidth - w - room, toY = h - tall - room, big = Math.min(at.width, at.height * 230 / 96);
    // It leaves from where it stood, not from off the screen.
    const x = mix(at.left + at.width / 2 - big / 2, toX, e), y = mix(Math.max(at.top, h * .1 - 60 * go), toY, e), s = mix(big / w, 1, e);
    float.style.transform = `translate(${x}px,${y}px) scale(${s})`;
    label();
  }
  function label() { const t = state === 'up' ? 'Time’s up. Done' : held ? 'Resume' : 'Pause'; if (float.getAttribute('aria-label') !== t) float.setAttribute('aria-label', t); }
  float.addEventListener('click', () => { if (state === 'on') pause(); else reset(true); });
  // The desk shows the same timer, and the last button is for pressing: it steps aside for both.
  const seen = new Map(), aside = () => { const on = [...seen.values()].some(Boolean); float.classList.toggle('aside', on); float.inert = on; }, sides = new IntersectionObserver(all => { for (const e of all) seen.set(e.target, e.intersectionRatio > .35); aside(); }, { threshold: [.3, .35, .4] });
  for (const e of document.querySelectorAll('#desk .toy, #night .bed' + (innerWidth < 761 ? ', #break .table, #town .toy, #yours .wheel, #pricing, #faq, footer' : ''))) sides.observe(e);
  if (innerWidth < 761) { const foot = new IntersectionObserver(all => { for (const e of all) seen.set(e.target, e.isIntersecting); aside(); }, { rootMargin: '-90% 0px 0px 0px' }); for (const e of document.querySelectorAll('main > section:not(#top) :is(h2, h3, .sub, .rack .tile, .fan, .two, .tones, .topics)')) foot.observe(e); }
  addEventListener('scroll', fly, { passive: true }); addEventListener('resize', fly);
  page.theme = id => { theme = id; big.set({ theme }); mini.set({ theme }); };
  show('idle'); say(); fly();
}
