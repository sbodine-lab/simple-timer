// A small working copy of the timer. The real one understands far more: see Sources/Understand.swift.
const $ = s => document.querySelector(s);
const timer = $('#timer'), field = $('#time'), pip = $('#pip'), hint = $('#hint');
const typing = $('.typing'), going = $('.going'), title = document.title;
let total = 0, end = 0, held = 0, tick = 0;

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
  timer.style.setProperty('--part', s / total);
  document.title = `${clock(Math.ceil(s))} · Simple Timer`;
}
function start(seconds, aim = '') {
  total = seconds; end = Date.now() + seconds * 1000; held = 0;
  aim = aim.trim();
  $('.aim').textContent = aim && aim[0].toUpperCase() + aim.slice(1); $('.aim').hidden = !aim;
  $('#pause').textContent = 'Pause'; $('#pause').hidden = false; $('#end').textContent = 'End';
  typing.hidden = true; going.hidden = false; timer.className = 'timer on';
  hint.textContent = 'In the app, this floats in the corner of your screen.';
  face('work'); clearInterval(tick); tick = setInterval(draw, 250); draw(); $('#pause').focus({ preventScroll: true });
}
function finish() {
  clearInterval(tick); timer.className = 'timer up';
  $('.left').textContent = document.title = 'Time’s up';
  $('#pause').hidden = true; $('#end').textContent = 'Done'; hint.textContent = 'Nice work.'; face('happy');
}
function reset() {
  clearInterval(tick); held = 0; timer.className = 'timer'; typing.hidden = false; going.hidden = true;
  field.value = ''; document.title = title; hint.textContent = 'Go on, it works.'; face('hello'); field.focus({ preventScroll: true });
}

timer.addEventListener('submit', e => {
  e.preventDefault();
  if (typing.hidden) return;
  const got = read(field.value || field.placeholder);
  if (got) start(got.seconds, got.aim); else { hint.textContent = 'Try 25, 1h 30m or until 3pm.'; face('wow'); }
});
document.querySelectorAll('[data-min]').forEach(b => b.addEventListener('click', () => start(b.dataset.min * 60)));
$('#pause').addEventListener('click', () => {
  if (held) { end = Date.now() + held * 1000; held = 0; tick = setInterval(draw, 250); }
  else { held = remaining(); clearInterval(tick); }
  $('#pause').textContent = held ? 'Resume' : 'Pause'; draw();
});
$('#end').addEventListener('click', reset);

// Pip leans toward the pointer a little, comes up when you are near, and hops when you tap.
if (matchMedia('(hover: hover) and (prefers-reduced-motion: no-preference)').matches) addEventListener('pointermove', e => {
  if (scrollY > innerHeight) return;
  const box = $('.stage').getBoundingClientRect(), dx = (e.clientX - box.left - box.width / 2) / innerWidth;
  pip.style.setProperty('--x', `${Math.max(-1, Math.min(1, dx * 2)) * 7}px`);
  pip.style.setProperty('--y', e.target === pip ? '-9px' : '0px');
}, { passive: true });
pip.addEventListener('click', () => { face('happy'); setTimeout(() => { if (/happy/.test(pip.src) && !timer.matches('.up')) face(typing.hidden ? 'work' : 'hello'); }, 1400); });

const ideas = ['25 outline the essay', '45 case practice', 'until 3pm invoices', '1h problem set', '30 follow-up emails'];
let idea = 0;
setInterval(() => { if (!field.value && !typing.hidden && !document.hidden) field.placeholder = ideas[idea = (idea + 1) % ideas.length]; }, 3200);

$('#ask').addEventListener('click', e => {
  const say = e.target.dataset.say;
  if (say) $('.answer').textContent = say === 'yes' ? 'Fair enough. Carry on.' : 'Hey. Back we go.';
});

// The town keeps your hours and your seasons, like the one in the app.
const now = new Date(), hour = now.getHours();
const season = ['winter', 'spring', 'summer', 'fall'][Math.floor((now.getMonth() + 1) % 12 / 3)];
$('#town').src = `img/town-${season}-${hour < 6 || hour >= 20 ? 'night' : 'day'}.webp`;

// Sections come in softly, once. Anything already on screen is simply there.
const seen = new IntersectionObserver(all => all.forEach(e => {
  if (e.isIntersecting) { e.target.classList.add('here'); seen.unobserve(e.target); }
}), { rootMargin: '0px 0px -8% 0px' });
document.querySelectorAll('section + section').forEach(s => {
  if (s.getBoundingClientRect().top > innerHeight) { s.classList.add('soft'); seen.observe(s); }
});
