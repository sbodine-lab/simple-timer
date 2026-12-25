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
  $('#pause').hidden = true; $('#end').textContent = 'Done'; hint.textContent = ''; face('happy');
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
  if (state === 'on') { face('wow'); setTimeout(() => state === 'on' && face('work'), 1600); }
});

// Pip leans toward the pointer a little, and hops when you tap.
if (matchMedia('(hover: hover) and (prefers-reduced-motion: no-preference)').matches) addEventListener('pointermove', e => {
  if (scrollY > innerHeight) return;
  const lean = (at, size) => Math.max(-1, Math.min(1, (at / size - .5) * 2));
  pip.style.setProperty('--x', `${lean(e.clientX, innerWidth) * 12}px`);
  pip.style.setProperty('--y', `${lean(e.clientY, innerHeight) * 7}px`);
}, { passive: true });
pip.addEventListener('click', () => { face('happy'); setTimeout(() => face({ idle: 'hello', on: 'work', up: 'happy' }[state]), 1400); });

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
  const pairs = [['Aurora', 'Moonlight'], ['Citrus', 'Melon'], ['Vinyl', 'Retro']];
  return pairs[(Math.floor(days / 7) % pairs.length + pairs.length) % pairs.length];
}
document.querySelectorAll('.week figure').forEach((f, i) => {
  const name = weekly(new Date())[i];
  f.querySelector('img').src = `img/timer-${name.toLowerCase()}.webp`; f.querySelector('figcaption').textContent = name;
});
$('.week').hidden = false;

// The small Mac: the pointer wanders off to YouTube, the timer asks, and Pip carries it back to the essay.
const desk = $('.desk'), stray = $('#stray'), float = $('.float'), later = s => new Promise(r => setTimeout(r, s * 1000));
new Image().src = 'img/timer-asks.webp';
function put(what, x, y, go) { desk.style.setProperty(`--${what}x`, x); desk.style.setProperty(`--${what}y`, y); if (go) desk.style.setProperty('--go', `${go}s`); }
stray.addEventListener('click', async () => {
  stray.disabled = true;
  put('p', 66, 34, .6); await later(.35);
  desk.classList.add('away'); await later(.9);
  float.src = 'img/timer-asks.webp'; await later(1.5);
  float.src = 'img/timer-classic.webp'; desk.classList.add('out'); put('c', 66, 35, .55); await later(.7);
  desk.classList.add('back');
  put('p', 31, 26, 1.1); put('c', 31, 27); await later(1.2);
  desk.classList.add('says'); await later(2.8);
  desk.classList.remove('says'); put('c', 77, 56, .6); await later(.45);
  float.src = 'img/timer-aim.webp'; desk.classList.remove('out', 'away', 'back'); await later(.3);
  stray.disabled = false;
});
