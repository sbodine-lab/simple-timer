// A small working copy of the timer. The real one understands far more: see Sources/Understand.swift.
const $ = s => document.querySelector(s);
const hero = $('.hero'), field = $('#time'), pip = $('#pip'), hint = $('#hint');
const idle = $('.idle'), going = $('.going'), title = document.title;
let total = 0, end = 0, held = 0, tick = 0;

/// The whole first screen is the timer: 'idle', 'on' or 'up'.
let state = 'idle';
function show(next) {
  state = next; hero.classList.toggle('on', next === 'on'); hero.classList.toggle('up', next === 'up');
  idle.inert = next !== 'idle'; going.inert = next === 'idle';
}
show('idle');

function face(name) {
  pip.src = `img/pip-${name}.webp`;
  pip.classList.remove('hop'); void pip.offsetWidth; pip.classList.add('hop');
}

/// Words for numbers at the start become digits: "an hour and a half", "twenty five minutes", "2 1/2 hours".
const small = 'zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen'.split(' ');
const tens = { twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90 };
const parts = { '½': .5, '1/2': .5, '¼': .25, '1/4': .25, '¾': .75, '3/4': .75, 'a half': .5, half: .5, 'a quarter': .25, quarter: .25, 'three quarters': .75 };
function digits(t) {
  const unit = '(hours?|hrs?|h|minutes?|mins?|m)(?![a-z])', part = '(½|¼|¾|1/2|1/4|3/4|a half|half|a quarter|quarter|three quarters)';
  t = t.replace(/^(twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)(?:[\s-]?(one|two|three|four|five|six|seven|eight|nine))?(?![a-z])/i,
    (_, a, b) => tens[a.toLowerCase()] + (b ? small.indexOf(b.toLowerCase()) : 0));
  t = t.replace(RegExp(`^${part}(?:\\s+of)?(?:\\s+an?)?\\s*${unit}`, 'i'), (_, p, u) => `${parts[p.toLowerCase()]} ${u}`);
  t = t.replace(RegExp(`^(${small.slice(1).join('|')}|an?)(?=\\s+(?:hour|hr|min|sec|and a|${small.slice(1).join('|')}|$)|\\s*$)`, 'i'), w => /^an?$/i.test(w) ? 1 : small.indexOf(w.toLowerCase()));
  t = t.replace(RegExp(`^(\\d+)\\s*(?:and\\s+)?${part}\\s*${unit}`, 'i'), (_, n, p, u) => `${+n + parts[p.toLowerCase()]} ${u}`);
  return t.replace(RegExp(`^(\\d+)\\s*${unit}\\s+and\\s+${part}(?![a-z])`, 'i'), (_, n, u, p) => `${+n + parts[p.toLowerCase()]} ${u}`);
}

/// "25 outline the essay", "1h 30m", "90 sec case math", "until 3:30pm invoices"
function read(text) {
  text = digits(text.trim().replace(/^(?:set\s+)?(?:a\s+)?(?:timer\s+)?(?:for|in)\s+(?=an?\s|\d|[a-z]+\s+(?:min|h))/i, '').replace(/^a\s+(?=\d)/i, ''));
  text = text.replace(/^,?(\d+),(\d)/, '$1.$2').replace(/^\.(\d)/, '0.$1').replace(/^(\d+)-(?=min|hour|sec)/i, '$1 ');
  let m = text.match(/^(?:until|till|til|by)\s+(\d{1,2})(?::([0-5]\d))?\s*(am|pm)?(?=\s|$)\s*(.*)$/i);
  if (m && +m[1] < 24) {
    const now = new Date(), at = new Date(now);
    let h = +m[1];
    if (m[3]) { if (h < 1 || h > 12) return null; h = h % 12 + (/pm/i.test(m[3]) ? 12 : 0); }
    at.setHours(h, +(m[2] || 0), 0, 0);
    while (at <= now) at.setTime(at.getTime() + (m[3] || h > 12 || h === 0 ? 24 : 12) * 36e5);
    return { seconds: (at - now) / 1000, aim: m[4] };
  }
  m = text.match(/^(\d+):([0-5]\d):([0-5]\d)(?=\s|$)\s*(.*)$/);
  if (m) return whole(m[1] * 3600 + m[2] * 60 + +m[3], m[4]);
  m = text.match(/^(\d+):([0-5]\d)\s*(?:h|hrs?|hours?)(?![a-z])\s*(.*)$/i);
  if (m) return whole(m[1] * 3600 + m[2] * 60, m[3]);
  m = text.match(/^(\d*):([0-5]\d)(?=\s|$)\s*(.*)$/);
  if (m) return whole(m[1] * 60 + +m[2], m[3]);
  const part = /^(\d+(?:\.\d+)?)\s*(days?|hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)(?![a-z])\.?\s*(?:(?:and|&|n|,)\s*(?=\d))?/i;
  let s = 0, rest = text, any = false;
  while ((m = rest.match(part))) {
    s += m[1] * { d: 86400, h: 3600, m: 60, s: 1 }[m[2][0].toLowerCase()];
    rest = rest.slice(m[0].length); any = true;
  }
  // "1h30" and "5m30", and "one hour thirty".
  if (any && (m = digits(rest).match(/^([0-5]?\d)$/))) return whole(s + m[1] * (s % 3600 ? 1 : 60), '');
  if (any) return whole(s, rest);
  m = text.match(/^(\d+(?:\.\d+)?)(?=\s|$)\s*(.*)$/);
  return m ? whole(m[1] * 60, m[2]) : null;
}
const whole = (seconds, aim) => seconds >= 1 ? { seconds: Math.min(seconds, 86400), aim } : null;

function clock(s) {
  const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, two = n => String(n).padStart(2, '0');
  return h ? `${h}:${two(m)}:${two(s % 60)}` : `${m}:${two(s % 60)}`;
}
const remaining = () => held || Math.max(0, (end - Date.now()) / 1000);

function draw() {
  const s = remaining();
  if (s <= 0) return finish();
  $('.left').textContent = clock(Math.ceil(s));
  hero.style.setProperty('--part', s / total);
  if (total > 60 && s <= 60 && !held && pip.src.includes('work')) look('wow'); // the last minute is worth watching
  if (!document.hidden) document.title = `${clock(Math.ceil(s))} · Simple Timer`;
}
function start(seconds, aim = '') {
  total = seconds; end = Date.now() + seconds * 1000; held = 0;
  aim = aim.trim();
  $('.aim').textContent = aim && aim[0].toUpperCase() + aim.slice(1);
  $('#pause').textContent = 'Pause'; $('#pause').hidden = false; $('#end').textContent = 'End';
  hint.textContent = '';
  show('on'); face('work'); clearInterval(tick); tick = setInterval(draw, 250); draw(); $('#pause').focus({ preventScroll: true });
}
function finish() {
  clearInterval(tick); show('up');
  $('.left').textContent = document.title = 'Time’s up';
  $('#pause').hidden = true; $('#end').textContent = 'Done'; hint.textContent = ''; look('cheer'); lap(pip);
}
function reset() {
  clearInterval(tick); held = 0; show('idle');
  field.value = ''; document.title = title; hint.textContent = 'Try it. Type a time, then a task.'; face('hello'); field.focus({ preventScroll: true });
}

$('#timer').addEventListener('submit', e => {
  e.preventDefault();
  const got = read(field.value || field.placeholder);
  if (got) start(got.seconds, got.aim); else { hint.textContent = 'Try 25, 1h 30m or until 3pm.'; face('wow'); field.focus(); }
});
$('#pause').addEventListener('click', () => {
  if (held) { end = Date.now() + held * 1000; held = 0; tick = setInterval(draw, 250); }
  else { held = remaining(); clearInterval(tick); }
  $('#pause').textContent = held ? 'Resume' : 'Pause'; draw();
});
$('#end').addEventListener('click', reset);

// Pip notices when you wander off to another tab.
document.addEventListener('visibilitychange', () => {
  if (state !== 'on' || held) return;
  if (document.hidden) { document.title = 'Hey. Back we go.'; return; }
  draw();
  if (state === 'on') { face('doubt'); setTimeout(() => state === 'on' && face('work'), 1600); }
});

let waking = false;
// Pip leans toward the pointer a little.
if (matchMedia('(hover: hover) and (prefers-reduced-motion: no-preference)').matches) addEventListener('pointermove', e => {
  if (scrollY > innerHeight || waking) return;
  const lean = (at, size) => Math.max(-1, Math.min(1, (at / size - .5) * 2));
  pip.style.setProperty('--x', `${lean(e.clientX, innerWidth) * 12}px`);
  pip.style.setProperty('--y', `${lean(e.clientY, innerHeight) * 7}px`);
}, { passive: true });
// How Pip moves, the same as in Sources/Pip.swift. Angles are in radians, to the right above zero.
const still = matchMedia('(prefers-reduced-motion: reduce)');
function play(el, seconds, at) {
  if (still.matches) return;
  el.getAnimations().forEach(a => a.id === 'move' && a.cancel());
  const n = 72, r = el.offsetWidth / 2;
  const frames = [...Array(n + 1).keys()].map(i => { const [turn, far, up] = i === n ? [0, 0, 0] : at(i / n * seconds); return { transform: `translate(${far * r}px, ${-up * r * 2}px) rotate(${turn}rad)` }; });
  el.animate(frames, { duration: seconds * 1000, id: 'move' });
}
/// Pushed over, and back up again.
function rock(el, push) { play(el, 1.5, t => { const a = push * 1.35 * Math.exp(-3.4 * t) * Math.sin(t * 2 * Math.PI * 1.7); return [a, a, 0]; }); }
/// Once round, like a hand going round the clock. Only for something finished, or three quick taps.
function lap(el) {
  play(el, 1.25, t => {
    if (t < .16) return [-.16 * Math.sin(t / .16 * Math.PI / 2), 0, 0];
    if (t < .7) { const k = (t - .16) / .54; return [-.16 + k * k * (3 - 2 * k) * (2 * Math.PI + .32), 0, .23 * 4 * k * (1 - k)]; }
    return [.16 * Math.exp(-6 * (t - .7)) * Math.cos((t - .7) * 2 * Math.PI * 2.2), 0, 0];
  });
}

// Pick Pip up and throw. Pip squashes on every wall, comes home and rocks until twelve is back at the top.
const toss = $('.toss');
const calm = () => look({ idle: 'hello', on: 'work', up: 'happy' }[state]);
let x = 0, y = 0, vx = 0, vy = 0, turn = 0, spin = 0, flat = 0, vflat = 0, along = 0, grab = null, flying = 0, last = 0, moving = 0, taps = 0, tapped = 0, settle = 0;
function look(name) { if (!pip.src.endsWith(`pip-${name}.webp`)) pip.src = `img/pip-${name}.webp`; }
function hit(speed, angle) { along = angle; vflat -= Math.min(speed / 170, 14); }
function swing(now) {
  const box = hero.getBoundingClientRect(), r = toss.offsetWidth / 2, home = toss.offsetLeft + r, top = toss.offsetTop + r;
  let time = Math.min((now - last) / 1000, .04); last = now;
  for (; time > 0; time -= .004) {
    const d = Math.min(time, .004);
    if (grab) { vx += ((grab.x - x) * 900 - vx * 42) * d; vy += ((grab.y - y) * 900 - vy * 42) * d; }
    else if (flying > 0) {
      flying -= d; vy += 2600 * d;
      const left = r - home, right = box.width - r - home, up = r - top, down = box.height - r - top;
      if (x < left && vx < 0 || x > right && vx > 0) { hit(Math.abs(vx), 0); vx *= -.72; }
      if (y < up && vy < 0) { hit(-vy, 90); vy *= -.6; }
      if (y > down && vy > 0) { if (vy > 160) hit(vy, 90); vy *= -.66; vx *= .9; if (vy > -160) flying = Math.min(flying, .12); }
      x = Math.max(left, Math.min(right, x)); y = Math.max(up, Math.min(down, y));
    } else { vx += (-x * 120 - vx * 13) * d; vy += (-y * 120 - vy * 13) * d; }
    x += vx * d; y += vy * d;
    if (flying > 0 && !grab) { spin = vx / r; turn += spin * d; if (flying - d <= 0) turn = Math.atan2(Math.sin(turn), Math.cos(turn)); }
    else { spin += ((Math.max(-.6, Math.min(.6, vx * .0006)) - turn) * 210 - spin * (grab ? 16 : 4.6)) * d; turn += spin * d; }
    vflat += (-flat * 700 - vflat * 17) * d; flat += vflat * d;
  }
  const speed = Math.hypot(vx, vy), pull = Math.min(speed / 9000, .16), way = pull > .02 ? Math.atan2(vy, vx) * 57.3 : along, tip = turn * 57.3, roll = flying > 0 || grab ? 0 : Math.max(-.7, Math.min(.7, turn)) * r * (1 - Math.min(1, Math.hypot(x, y) / 46)), s = 1 + pull + Math.max(-.32, Math.min(.2, flat));
  toss.style.transform = `translate(${x + roll}px, ${y}px) rotate(${way}deg) scale(${s}, ${1 / s}) rotate(${tip - way}deg)`;
  if (!grab && flying <= 0 && speed < 6 && Math.hypot(x, y) < .6 && Math.abs(flat) < .004 && Math.abs(turn) < .006 && Math.abs(spin) < .08) {
    x = y = vx = vy = spin = turn = flat = vflat = moving = 0; toss.style.transform = ''; return calm();
  }
  if (!grab && flying <= 0) look('cheer');
  moving = requestAnimationFrame(swing);
}
toss.addEventListener('pointerdown', e => {
  if (e.button) return;
  toss.setPointerCapture(e.pointerId);
  grab = { id: e.pointerId, dx: e.clientX - x, dy: e.clientY - y, x, y, far: false };
});
toss.addEventListener('pointermove', e => {
  if (!grab || e.pointerId !== grab.id) return;
  grab.x = e.clientX - grab.dx; grab.y = e.clientY - grab.dy;
  if (!grab.far && Math.hypot(grab.x - x, grab.y - y) < 6 || still.matches) return;
  grab.far = true; look('wow');
  if (!moving) { last = performance.now(); moving = requestAnimationFrame(swing); }
});
function drop(e) {
  if (!grab || e.pointerId !== grab.id) return;
  const far = grab.far; grab = null; if (far) taps = 0;
  if (far) flying = Math.hypot(vx, vy) > 700 ? 2.6 : 0;
  else if (e.type === 'pointerup' && !moving) {
    // Away from the side you tapped.
    const b = toss.getBoundingClientRect(), off = Math.max(-1, Math.min(1, (e.clientX - b.x) / b.width * 2 - 1));
    taps = e.timeStamp - tapped < 450 ? taps + 1 : 1; tapped = e.timeStamp;
    if (taps % 3) { look('happy'); rock(pip, off > 0 ? -.2 - .2 * off : .2 - .2 * off); } else { look('cheer'); lap(pip); }
    clearTimeout(settle); settle = setTimeout(() => moving || grab || calm(), 1500);
  }
}
toss.addEventListener('pointerup', drop); toss.addEventListener('pointercancel', drop);

// Left alone Pip nods off, and on waking looks away as if nothing happened.
let stirred = performance.now(), dozing = false;
setInterval(() => {
  if (dozing || waking || moving || still.matches || state !== 'idle' || document.hidden || scrollY > innerHeight || performance.now() - stirred < 45000) return;
  dozing = true; look('rest'); toss.classList.add('doze');
}, 1000);
async function stir() {
  stirred = performance.now();
  if (!dozing) return;
  dozing = false; waking = true; toss.classList.remove('doze'); face('wow');
  await later(.55); if (state === 'idle' && !moving) look('happy');
  pip.style.setProperty('--x', '16px'); pip.style.setProperty('--y', '-9px');
  await later(.9); waking = false; pip.style.setProperty('--x', 0); pip.style.setProperty('--y', 0);
  if (state === 'idle' && !moving) calm();
}
for (const what of ['pointermove', 'pointerdown', 'keydown', 'scroll']) addEventListener(what, stir, { passive: true });

const ideas = ['1 min stretch', '25 outline the essay', '45 practice piano', 'until 3pm invoices', '1h problem set', '30 follow-up emails'];
let idea = 0;
setInterval(() => { if (!field.value && state === 'idle' && !document.hidden) field.placeholder = ideas[idea = (idea + 1) % ideas.length]; }, 3200);

// The town starts at your hour and your season, like the one in the app. Each press moves on half a season.
const now = new Date(), hour = now.getHours(), town = $('#town');
let step = Math.floor((now.getMonth() + 1) % 12 / 3) * 2 + (hour < 6 || hour >= 20 ? 1 : 0);
const view = n => `img/town-${['winter', 'spring', 'summer', 'fall'][Math.floor(n / 2) % 4]}-${n % 2 ? 'night' : 'day'}.webp`;
town.src = view(step);
$('#season').addEventListener('click', async () => {
  const mine = ++step, next = new Image();
  next.src = view(mine);
  try { await next.decode(); } catch { return; }
  if (mine === step) town.src = next.src;
  new Image().src = view(mine + 1);
});

// This week's two themes, by the same calendar as Sources/Weekly.swift: a new pair every Monday at four in the morning.
function weekly(date) {
  const d = new Date(date - 4 * 36e5), days = (Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) - Date.UTC(2026, 11, 21)) / 864e5;
  const pairs = [['Aurora', 'Moonlight'], ['Citrus', 'Melon'], ['Blossom', 'Lavender'], ['Cobalt', 'Cloud']];
  return pairs[(Math.floor(days / 7) % pairs.length + pairs.length) % pairs.length];
}
document.querySelectorAll('.week figure').forEach((f, i) => {
  const name = weekly(new Date())[i];
  f.querySelector('img').src = `img/timer-${name.toLowerCase()}.webp`; f.querySelector('figcaption').textContent = name;
});
$('.week').hidden = false;

// The small Mac: the pointer wanders off to YouTube, the timer asks, and Pip carries it back to the essay.
const desk = $('.desk'), carrier = $('.carrier img'), stray = $('#stray'), float = $('.float'), later = s => new Promise(r => setTimeout(r, s * 1000));
['timer-asks', 'pip-push', 'pip-cheer', 'pip-rest', 'pip-wow', 'pip-happy', 'pip-work'].forEach(n => new Image().src = `img/${n}.webp`);
function put(what, x, y, go) { desk.style.setProperty(`--${what}x`, x); desk.style.setProperty(`--${what}y`, y); if (go) desk.style.setProperty('--go', `${go}s`); }
stray.addEventListener('click', async () => {
  stray.disabled = true; carrier.src = 'img/pip-doubt.webp';
  put('p', 66, 34, .6); await later(.35);
  desk.classList.add('away'); await later(.9);
  float.src = 'img/timer-asks.webp'; await later(1.5);
  float.src = 'img/timer-classic.webp'; desk.classList.add('out'); put('c', 66, 35, .55); await later(.7);
  desk.classList.add('back'); carrier.src = 'img/pip-push.webp';
  put('p', 31, 26, 1.1); put('c', 31, 27); await later(1.2);
  desk.classList.add('says'); carrier.src = 'img/pip-happy.webp'; rock(carrier, -.3); await later(2.8);
  desk.classList.remove('says'); put('c', 77, 56, .6); await later(.45);
  float.src = 'img/timer-aim.webp'; desk.classList.remove('out', 'away', 'back'); await later(.3);
  stray.disabled = false;
});

// Hold to build: 10, 25 and 45 minutes put up a small, a usual and a big one, as in Sources/Town.swift.
const island = $('#island'), kinds = [['cottage', 'home', 'villa'], ['schoolhouse', 'school', 'campus'], ['branch', 'bank', 'hq'], ['cottage-b', 'home-b', 'villa-b'], ['cottage-h', 'home-h', 'villa-h']];
const wide = { villa: 446, 'villa-b': 446, 'villa-h': 446, campus: 520, hq: 670 }, picture = n => `img/build/${n}.webp`;
const spots = [[0, 0], [1, 0], [0, 1], [2, 0], [1, 1], [0, 2], [2, 1], [1, 2], [2, 2]].map(([i, j]) => {
  const spot = document.createElement('span'), plot = new Image();
  spot.className = 'spot'; spot.style.setProperty('--i', i); spot.style.setProperty('--j', j);
  plot.src = picture('plot'); plot.alt = ''; plot.draggable = false; spot.append(plot); island.append(spot);
  return spot;
});
let built = 0, rising = null, kind = 0;
function stand(spot, name) {
  const p = spot.piece || new Image();
  p.src = picture(name); p.alt = ''; p.draggable = false; p.style.setProperty('--w', wide[name] || 384);
  if (!spot.piece) { spot.piece = p; spot.append(p); }
  return p;
}
for (const name of ['hq', 'home', 'schoolhouse', 'villa-b', 'cottage-h', 'school']) stand(spots[built++], name);
const near = new IntersectionObserver(all => { if (all.some(e => e.isIntersecting)) { near.disconnect(); kinds.flat().forEach(n => new Image().src = picture(n)); } }, { rootMargin: '600px' });
near.observe(island);

const go = (el, frames, time, more) => still.matches ? null : el.animate(frames, { duration: time, ...more });
function lift() {
  if (rising || built >= spots.length) return;
  const spot = spots[built], names = kinds[kind++ % kinds.length], tag = document.createElement('b');
  rising = { spot, names, tag, size: -1 }; spot.append(tag);
  const next = () => {
    const n = ++rising.size, p = stand(spot, names[n]);
    tag.textContent = ['10 min', '25 min', '45 min'][n];
    p.style.transform = 'translateY(-18%)';
    go(p, [{ transform: `translateY(${n ? -18 : -6}%) scale(${n ? .84 : .3})` }, { transform: 'translateY(-21%) scale(1.08)', offset: .55 }, { transform: 'translateY(-18%)' }], 340, { easing: 'ease-out' });
    go(tag, [{ scale: .8 }, { scale: 1.12 }, { scale: 1 }], 260);
    if (n < 2) rising.wait = setTimeout(next, 620);
  };
  next();
}
function land(keep = true) {
  if (!rising) return;
  const { spot, tag, wait } = rising, p = spot.piece; rising = null; clearTimeout(wait);
  if (!keep) { p.remove(); spot.piece = null; tag.remove(); kind--; return; }
  built++; p.style.transform = '';
  go(p, [{ transform: 'translateY(-18%)', easing: 'cubic-bezier(.6, 0, 1, .7)' }, { transform: 'none', offset: .32, easing: 'ease-out' }, { transform: 'scale(1.14, .8)', offset: .46 }, { transform: 'scale(.95, 1.07)', offset: .68 }, { transform: 'scale(1.02, .98)', offset: .85 }, { transform: 'none' }], 560);
  go(spot, [{ translate: '0 0' }, { translate: '0 9px', easing: 'ease-out' }, { translate: '0 -2px' }, { translate: '0 0' }], 380, { delay: 180 });
  if (!still.matches) for (let k = 0; k < 8; k++) {
    const puff = document.createElement('i'), a = k / 8 * 6.28, far = 90 + k % 3 * 16; spot.append(puff);
    puff.animate([{ opacity: .9, transform: 'scale(.4)' }, { opacity: 0, transform: `translate(${Math.cos(a) * far}%, 0) translate(${Math.cos(a) * 60}px, ${Math.sin(a) * 26}px) scale(1.3)` }], { duration: 480, delay: 175, easing: 'ease-out' }).onfinish = () => puff.remove();
  }
  setTimeout(() => tag.remove(), 700);
  if (built === spots.length) setTimeout(grown, 1100);
}
/// Every plot is full, so here is what a few weeks of work look like.
async function grown() {
  const town = $('#season'), had = document.activeElement === island;
  try { const next = new Image(); next.src = $('#town').src; await next.decode(); } catch { }
  town.hidden = false;
  go(town, [{ opacity: 0, transform: 'scale(1.12)' }, { opacity: 1, transform: 'none' }], 800, { easing: 'cubic-bezier(.2, .8, .2, 1)' });
  const out = go(island, [{ opacity: 1, transform: 'none' }, { opacity: 0, transform: 'scale(.55)' }], 600, { easing: 'cubic-bezier(.4, 0, .2, 1)', fill: 'forwards' });
  if (out) await out.finished;
  island.hidden = true; if (had) town.focus({ preventScroll: true });
  $('#how').textContent = 'Press the town to see it at night and in other seasons.';
}
let byHand = false;
island.addEventListener('pointerdown', e => { if (!e.button) { byHand = true; if (e.pointerType !== 'touch') island.setPointerCapture(e.pointerId); lift(); } });
island.addEventListener('pointerup', () => land()); island.addEventListener('pointercancel', () => land(false));
island.addEventListener('contextmenu', e => e.preventDefault());
island.addEventListener('keydown', e => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); if (!e.repeat) lift(); } });
island.addEventListener('keyup', e => { if (e.key === ' ' || e.key === 'Enter') land(); });
island.addEventListener('blur', () => land(false));
island.addEventListener('click', () => { if (!byHand) { lift(); land(); } byHand = false; }); // a screen reader only clicks

// Pip isn't having it, and rocks once as you get there.
const no = $('#no'), there = new IntersectionObserver(all => { if (all.some(e => e.isIntersecting)) { there.disconnect(); rock(no, .3); } }, { threshold: 1 });
there.observe(no);
