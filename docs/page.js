// A small working copy of the timer. The real one understands far more: see Sources/Understand.swift.
const $ = s => document.querySelector(s);
const timer = $('#timer'), field = $('#time'), pip = $('#pip'), hint = $('#hint');
const typing = $('.typing'), going = $('.going'), title = document.title;
let total = 0, end = 0, held = 0, tick = 0;

function face(name) {
  pip.src = `img/pip-${name}.webp`;
  pip.classList.remove('hop'); void pip.offsetWidth; pip.classList.add('hop');
}

/// "25 outline the essay", "1h 30m", "90 sec case math", "until 3:30pm invoices"
function read(text) {
  text = text.trim();
  let m = text.match(/^(?:until|till|til|by)\s+(\d{1,2})(?::([0-5]\d))?\s*(am|pm)?(?=\s|$)\s*(.*)$/i);
  if (m && +m[1] < 24) {
    const now = new Date(), at = new Date(now);
    let h = +m[1];
    if (m[3]) { if (h < 1 || h > 12) return null; h = h % 12 + (/pm/i.test(m[3]) ? 12 : 0); }
    at.setHours(h, +(m[2] || 0), 0, 0);
    while (at <= now) at.setTime(at.getTime() + (m[3] || h > 12 || h === 0 ? 24 : 12) * 36e5);
    return { seconds: (at - now) / 1000, aim: m[4] };
  }
  m = text.match(/^(\d+):([0-5]\d)(?=\s|$)\s*(.*)$/);
  if (m) return whole(m[1] * 60 + +m[2], m[3]);
  const part = /^(\d+(?:\.\d+)?)\s*(hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)(?![a-z])\s*(?:and\s+(?=\d))?/i;
  let s = 0, rest = text, any = false;
  while ((m = rest.match(part))) {
    s += m[1] * { h: 3600, m: 60, s: 1 }[m[2][0].toLowerCase()];
    rest = rest.slice(m[0].length); any = true;
  }
  if (any && s % 3600 === 0 && (m = rest.match(/^([0-5]?\d)$/))) return whole(s + m[1] * 60, ''); // 1h30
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
