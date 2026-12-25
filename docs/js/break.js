// A break: pick what you follow and he deals up to five cards. Read them, and then it is over. In the app the headlines are real; these are from his town, because this page loads nothing from anyone.
import { Ball, grab, clamp, still } from './ball.js';

const colors = { business: '#2f9e6b', politics: '#7a68d8', technology: '#3c8df0', world: '#e0762c', science: '#1497a5', sports: '#c9930f' };
/// Three for each topic.
const news = {
  business: ['Baker makes a bun so fluffy the mayor takes a nap on it', 'Flower shop gives every new neighbor a daisy', 'Ice cream truck sprouts wings, delivers to treehouses'],
  politics: ['Town votes to give every duck a tiny drum', 'Council approves a new garden beside the school', 'Children choose the names for three new streets'],
  technology: ['Pip builds a doorbell that shouts “YOU’RE HERE!”', 'Library starts a weekly laptop repair night', 'New map shows the sunniest benches in town'],
  world: ['Duck marching band sets off on world tour by bathtub', 'Two seaside towns trade packets of wildflower seeds', 'Sister schools meet for a picnic on the bridge'],
  science: ['Fireflies spell out a giant HELLO over the river', 'Observatory opens its roof for the meteor shower', 'Butterflies return to the school garden'],
  sports: ['Pip rolls downhill and wins three races in a row', 'Neighbors clear the pond for a moonlit skate', 'Whole town joins in as duck band plays its first halftime show'],
};
const words = { paper: 'Pip’s Town Gazette', end: 'That’s the whole paper. Take it away, ducks!', next: 'Show the next headline' };

export default function (el, page) {
  const $ = s => el.querySelector(s), keys = [...el.querySelectorAll('[data-topic]')], said = $('[aria-live]'), pile = $('.pile'), name = t => keys.find(k => k.dataset.topic === t).textContent;
  const on = [], turn = {}; // the last one picked comes first, and picking it again brings another headline
  let cards = [], over = false, side = 1, asked = false;

  // MARK: Pip
  const pip = new Ball({ mood: 'happy', label: 'Pip, resting on a pile of cards' }), seat = $('.seat'); let sleepy = 0, moody = 0;
  const doze = after => { clearTimeout(sleepy); sleepy = setTimeout(() => { if (pip.move) return doze(1200); pip.face('rest'); pip.look(0, .3); }, still.matches ? 0 : after); };
  const react = (mood, after = 0) => { clearTimeout(moody); clearTimeout(sleepy); moody = setTimeout(() => { if (!pip.move) pip.face(mood); }, after); };
  seat.append(pip.el);
  grab(pip, { area: () => el.getBoundingClientRect(), mood: () => { if (!on.length || over) doze(1800); return 'happy'; }, tapped: () => (!on.length || over) && doze(2200) });
  page.seat(seat, pip, {
    low: .74,
    arrive: () => { pip.face('happy'); pip.squash(8); if (!on.length) doze(1500); },
    leave: () => { clearTimeout(sleepy); clearTimeout(moody); },
    rest: () => { pip.x = pip.y = pip.vx = pip.vy = 0; pip.move = null; pip.rides = false; pip.look(0, 0); pip.face('happy'); },
  });

  // MARK: The cards
  function make(topic, line) {
    const c = document.createElement('div'); c.className = 'card'; c.innerHTML = '<div class="turn"><div class="back"></div><div class="front"><b></b><p></p><small></small></div></div>'; c.line = line; c.topic = topic;
    if (topic) { c.style.setProperty('--paper', colors[topic]); c.querySelector('b').textContent = name(topic); c.querySelector('small').textContent = words.paper; } else if (line) c.classList.add('last');
    c.querySelector('p').textContent = line || ''; return c;
  }
  /// The pile as it lies: the top one straight, the others a little askew under it.
  function lay() { cards.forEach((c, i) => { c.style.zIndex = 20 - i; c.style.transform = i ? `translate(${[0, 5, -6, 4, -3, 2][i % 6]}px,${Math.min(i, 4) * 6}px) rotate(${[0, 1.5, -1.9, 1.1, -.8, .5][i % 6]}deg) scale(${1 - Math.min(i, 4) * .012})` : ''; c.classList.toggle('up', !i && !!c.line); }); }
  function read() { const c = cards[0]; over = !c.topic && !!c.line; asked = false; said.textContent = c.topic ? `${name(c.topic)}. ${c.line}` : c.line || ''; }
  function deal() {
    const five = []; for (const t of on) turn[t] ??= 0;
    for (let k = 0; five.length < Math.min(5, on.length * 3); k++) { const t = on[k % on.length]; five.push(make(t, news[t][(turn[t] + Math.floor(k / on.length)) % 3])); }
    const old = cards; cards = on.length ? [...five, make('', words.end)] : [0, 1, 2, 3, 4].map(() => make());
    // The old ones go under as the new ones land on them, one after another.
    pile.append(...cards); lay(); if (still.matches) old.forEach(c => c.remove()); else {
      old.forEach(c => { c.style.zIndex = 0; c.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 200, fill: 'forwards' }).onfinish = () => c.remove(); });
      cards.forEach((c, i) => c.animate([{ opacity: 0, transform: `translate(${i % 2 ? 90 : -90}px,-46px) rotate(${i % 2 ? 14 : -14}deg)` }, { opacity: 1, offset: .4 }, { opacity: 1, transform: c.style.transform || 'none' }], { duration: 300, delay: (cards.length - 1 - i) * 48, easing: 'cubic-bezier(.2,.8,.3,1)', fill: 'backwards' }));
    }
    read(); if (pip.hidden || pip.move) return;
    if (on.length) { pip.hop(.34); pip.look(0, .6); react('happy', 120); } else { pip.squash(3); doze(900); }
  }
  /// The top one goes, to one side or the way it was thrown.
  function next(way, from = 0) {
    if (!on.length) { keys[0].click(); return; }
    if (over && asked) { for (const t of on) turn[t]++; return deal(); }                     // all right then
    if (over) { asked = true; if (!pip.move) { pip.face('doubt'); pip.look(0, 0); pip.rock(.22); doze(1500); } return; }
    const c = cards.shift(), d = way || (side = -side); c.style.zIndex = 40; lay(); read();
    if (still.matches) c.remove(); else c.animate([{ transform: `translate(${from}px,${Math.abs(from) * .05}px) rotate(${from * .05}deg)` }, { transform: `translate(${d * (pile.offsetWidth * .9 + 120)}px,40px) rotate(${d * 24}deg)`, opacity: 1, offset: .7 }, { transform: `translate(${d * (pile.offsetWidth * 1.15 + 160)}px,90px) rotate(${d * 30}deg)`, opacity: 0 }], { duration: 440, easing: 'cubic-bezier(.3,.5,.5,1)' }).onfinish = () => c.remove();
    if (pip.hidden || pip.move) return;
    pip.look(d * .9, .2); pip.squash(3); react(over ? 'happy' : ['doubt', 'happy', 'wow'][cards.length % 3], 260); setTimeout(() => pip.look(0, over ? 0 : .6), 330); if (over) doze(2400);
  }

  // Tap it, or throw it aside.
  let down = null, slid = false;
  pile.addEventListener('pointerdown', e => { if (e.button || over || !on.length) return; down = { x: e.clientX, t: e.timeStamp, id: e.pointerId }; slid = false; });
  pile.addEventListener('pointermove', e => {
    if (!down || e.pointerId !== down.id) return; const dx = e.clientX - down.x; if (!slid && Math.abs(dx) < 6) return;
    if (!slid) { slid = true; pile.setPointerCapture(down.id); cards[0].classList.add('held'); } cards[0].style.transform = `translate(${dx}px,${Math.abs(dx) * .05}px) rotate(${dx * .05}deg)`; pip.look(clamp(dx / 160, -1, 1), .4);
  });
  const up = e => {
    if (!down || e.pointerId !== down.id) return; const dx = e.clientX - down.x, fast = Math.abs(dx) / Math.max(1, e.timeStamp - down.t) > .55; down = null; if (!slid) return; cards[0].classList.remove('held');
    if (e.type === 'pointerup' && (Math.abs(dx) > pile.offsetWidth * .26 || fast && Math.abs(dx) > 24)) { cards[0].style.transform = ''; next(Math.sign(dx), dx); } else { lay(); pip.look(0, .6); }
  };
  pile.addEventListener('pointerup', up); pile.addEventListener('pointercancel', up);
  pile.addEventListener('click', () => { if (slid) { slid = false; return; } next(); });
  pile.addEventListener('dragstart', e => e.preventDefault());

  for (const k of keys) k.addEventListener('click', () => {
    const t = k.dataset.topic, had = on.indexOf(t); k.setAttribute('aria-pressed', had < 0);
    if (had < 0) { on.unshift(t); if (t in turn) turn[t]++; } else on.splice(had, 1);
    deal();
  });
  pile.setAttribute('aria-label', words.next); deal();
}
