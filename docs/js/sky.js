// One day from the top of the page to the bottom: morning, noon, afternoon, evening, night. What drifts by depends on the time of year.
import { clamp, mix, smooth, still } from './ball.js';
import { world } from './worlds.js';

const sky = document.querySelector('#sky'), stars = sky.querySelector('.stars'), sun = sky.querySelector('.sun'), root = document.documentElement, bar = document.querySelector('meta[name=theme-color]');
const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), blend = (a, b, k) => a.map((v, i) => mix(v, b[i], k)), css = c => `rgb(${c.map(v => Math.round(v)).join()})`;
/// Top, middle and bottom of the screen, and where the sun is: across, down (in hundredths of the window), and how red.
const hours = {
  morning: ['#b4d9fb', '#e6effb', '#ffe8dc'], noon: ['#8bcafb', '#c4e5fd', '#ecf8ff'], midday: ['#a3d6fa', '#d6eefa', '#fbfaf0'], afternoon: ['#b4def2', '#e6f3ec', '#fff3d4'],
  golden: ['#ffe0a6', '#ffedc8', '#fff7e6'], sunset: ['#ffc3a4', '#ffd8bc', '#ffeeda'], dusk: ['#5f57a6', '#c97fa6', '#ffae88'], night: ['#0d1230', '#1a2350', '#2b3570'],
};
/// It keeps to the open sides and is straight above the page, out of sight, while it crosses the middle.
const suns = { morning: [9, 70, .5], noon: [10, 17, 0], midday: [50, -12, 0], afternoon: [90, 15, .1], golden: [92, 30, .45], sunset: [88, 88, .8], dusk: [87, 112, 1], night: [86, 130, 1] };
if (innerWidth < 761) suns.morning = [6, 75, .5]; // between the words and the button on a phone
const tint = rgb(world.tint);
const stops = Object.fromEntries(Object.entries(hours).map(([n, c]) => [n, c.map(h => blend(rgb(h), tint, n === 'night' ? 0 : n === 'dusk' ? .06 : .14))]));
const own = { ...stops }, shade = {};
// What is in the air: a few soft shapes on one canvas.
const canvas = sky.querySelector('canvas'), pen = canvas.getContext('2d'); let going = 0, blowing = [], night = false, shine = false;
let parts = [], words = [], was = '';

export function layout() { parts = [...document.querySelectorAll('[data-hour]')].filter(el => el.offsetHeight).map(el => { const b = el.getBoundingClientRect(); return { hour: el.dataset.hour, top: b.top + scrollY, bottom: b.bottom + scrollY }; });
  // Words that stand on the sky, and how far down the page.
  words = [...document.querySelectorAll('main h2, main .sub, #yours h3, #yours .called, #yours .week p, #night .end-stage > p')].map(el => { const b = el.getBoundingClientRect(); return { el, at: b.top + scrollY + b.height / 2 }; }); was = ''; paint(); }
/// A section can bring its own three colours while you are there, and how dark it is, from 0 to 1, for the stars. null gives the sky back.
export function borrow(hour, colors, dark = 0) { if (colors) { stops[hour] = colors.map(c => Array.isArray(c) ? c : rgb(c)); shade[hour] = dark; } else { stops[hour] = own[hour]; delete shade[hour]; } was = ''; paint(); }
const darkness = hour => shade[hour] ?? (hour === 'night' ? 1 : 0);

/// Words turn light as soon as the sky right behind them is darker than dark words can bear.
const deep = c => { const [r, g, b] = c.map(v => (v /= 255) <= .04 ? v / 12.9 : ((v + .055) / 1.055) ** 2.4); return .2126 * r + .7152 * g + .0722 * b < .2; };
function read(c) {
  for (const w of words) { const y = (w.at - scrollY) / innerHeight; if (y < -.2 || y > 1.2) continue; const d = deep(y < .55 ? blend(c[0], c[1], clamp(y / .55, 0, 1)) : blend(c[1], c[2], clamp((y - .55) / .45, 0, 1))); if (d !== w.dim) { w.dim = d; w.el.classList.toggle('dim', d); w.el.classList.toggle('lit', !d); } }
}

export function paint() {
  const mid = scrollY + innerHeight * .55, first = parts[0]?.hour || 'morning'; let c = stops[first], dark = darkness(first), at = suns[first];
  // One hour fades into the next, and into the one after that if it is already on its way. Dusk has the sky to itself for a moment before the night comes.
  for (let i = 1; i < parts.length; i++) {
    const n = parts[i], [late, far] = { dusk: [.06, .24], night: [.3, .3] }[n.hour] || [0, .38], edge = (parts[i - 1].bottom + n.top) / 2 + innerHeight * late, reach = Math.max(200, innerHeight * far), k = smooth(mid, edge - reach, edge + reach); if (k <= 0) continue;
    c = c.map((v, j) => blend(v, stops[n.hour][j], k)); dark = mix(dark, darkness(n.hour), k); at = blend(at, suns[n.hour], k);
  }
  read(c);
  const now = `linear-gradient(${css(c[0])},${css(c[1])} 55%,${css(c[2])})`;
  if (now === was) return; was = now;
  sky.style.background = now; bar.content = css(c[0]); stars.style.opacity = clamp(dark * 1.6 - .6, 0, 1); if (dark > .5 !== night) { night = !night; if (blowing[0] !== blowing[1]) blow(blowing[+night]); }
  sun.style.transform = `translate(${at[0]}vw,${at[1]}vh)`; sun.style.setProperty('--red', at[2].toFixed(3)); sun.style.opacity = clamp(1 - dark * 1.4, 0, 1);
  root.classList.toggle('dim', deep(c[0]));
  canvas.style.opacity = blowing[0] === blowing[1] ? 1 - (shine ? .15 : .58) * dark : Math.abs(dark * 2 - 1) * (night && !shine ? .42 : 1); root.style.setProperty('--dark', dark.toFixed(3));
}

const kinds = {
  snow: { many: 46, size: [2, 6], fall: [22, 52], sway: 16, draw: (b) => { pen.fillStyle = `rgba(255,255,255,${b.a})`; pen.beginPath(); pen.arc(0, 0, b.s, 0, 7); pen.fill(); } },
  petals: { many: 20, size: [5, 9], fall: [26, 48], sway: 40, turn: 1, draw: b => leaf(b, '#f7b9c8') },
  leaves: { many: 16, size: [6, 11], fall: [34, 60], sway: 46, turn: 1, draw: b => leaf(b, ['#e8913f', '#d9663a', '#e9b44c'][b.n % 3]) },
  hearts: { many: 12, size: [6, 11], fall: [-34, -18], sway: 20, draw: b => { pen.fillStyle = `rgba(250,71,97,${b.a * .6})`; const s = b.s; pen.beginPath(); pen.moveTo(0, s * .8); pen.bezierCurveTo(-s * 1.4, -s * .2, -s * .6, -s * 1.1, 0, -s * .35); pen.bezierCurveTo(s * .6, -s * 1.1, s * 1.4, -s * .2, 0, s * .8); pen.fill(); } },
  lanterns: { many: 9, size: [9, 16], fall: [-26, -14], sway: 14, glows: 1, draw: b => { pen.fillStyle = `rgba(232,64,58,${b.a * .85})`; pen.beginPath(); pen.ellipse(0, 0, b.s, b.s * .82, 0, 0, 7); pen.fill(); pen.fillStyle = `rgba(255,205,110,${b.a})`; pen.fillRect(-b.s * .4, -b.s * .95, b.s * .8, b.s * .18); pen.fillRect(-b.s * .4, b.s * .77, b.s * .8, b.s * .18); } },
  sprinkles: { many: 26, size: [4, 7], fall: [36, 66], sway: 14, turn: 1, draw: b => { pen.strokeStyle = ['#f58fb0', '#7cc6ea', '#f8cf5f', '#8fd6b4', '#b79be8'][b.n % 5]; pen.globalAlpha = b.a * .9; pen.lineCap = 'round'; pen.lineWidth = b.s * .55; pen.beginPath(); pen.moveTo(0, -b.s); pen.lineTo(0, b.s); pen.stroke(); pen.globalAlpha = 1; } },
  rain: { many: 54, size: [9, 17], fall: [420, 620], sway: 0, draw: b => { pen.strokeStyle = `rgba(86,128,160,${b.a * .34})`; pen.lineCap = 'round'; pen.lineWidth = 1.6; pen.beginPath(); pen.moveTo(0, 0); pen.lineTo(-b.s * .12, b.s); pen.stroke(); } },
  seeds: { many: 15, size: [7, 12], fall: [10, 24], sway: 70, draw: b => { pen.strokeStyle = `rgba(110,132,165,${b.a * .6})`; pen.lineWidth = 1.1; pen.lineCap = 'round'; pen.rotate(Math.sin(b.p * .8) * .35); pen.beginPath(); pen.moveTo(0, b.s); pen.lineTo(0, 0); for (let i = -3; i <= 3; i++) { pen.moveTo(0, 0); pen.lineTo(Math.sin(i * .42) * b.s * .8, -Math.cos(i * .42) * b.s * .8); } pen.stroke(); } },
  fireflies: { many: 18, size: [2, 3.4], fall: [-8, 8], sway: 60, glows: 1, draw: b => glow(b.s, '255,232,130', b.a * Math.max(0, Math.sin(b.p * 1.3 + b.n)) ** 2) },
  spores: { many: 26, size: [1.6, 3.4], fall: [-22, -9], sway: 26, glows: 1, draw: b => glow(b.s, b.n % 3 ? '140,240,214' : '196,160,255', b.a * (.45 + .4 * Math.sin(b.p * 1.6))) },
  // One soft burst after another, high up.
  fireworks: { many: 3, few: 1, size: [90, 170], fall: [0, 0], sway: 0, glows: 1, draw: b => {
    const age = b.p + b.n * 1.5, t = age % 4.5; if (t > 2) { b.x = innerWidth * (.12 + .76 * Math.random()); b.y = innerHeight * (.12 + .3 * Math.random()); return; }
    const out = b.s * (1 - (1 - t / 2) ** 3), a = (1 - t / 2) ** 1.4; pen.fillStyle = `rgba(${['255,214,120', '255,140,160', '150,205,255'][(b.n + Math.floor(age / 4.5)) % 3]},${a * .8})`;
    for (let i = 0; i < 34; i++) { const g = i / 34 * 2 * Math.PI, far = out * (i % 2 ? 1 : .62); pen.beginPath(); pen.arc(Math.cos(g) * far, Math.sin(g) * far + t * t * 9, 2.8 * (1 - t / 3), 0, 7); pen.fill(); }
  } },
};
function leaf(b, color) { pen.globalAlpha = b.a; pen.fillStyle = color; const s = b.s; pen.beginPath(); pen.moveTo(0, -s); pen.quadraticCurveTo(s * .9, 0, 0, s); pen.quadraticCurveTo(-s * .9, 0, 0, -s); pen.fill(); pen.globalAlpha = 1; }
function glow(s, color, a) { const g = pen.createRadialGradient(0, 0, 0, 0, 0, s * 4); g.addColorStop(0, `rgba(${color},${a})`); g.addColorStop(.25, `rgba(${color},${a * .5})`); g.addColorStop(1, `rgba(${color},0)`); pen.fillStyle = g; pen.fillRect(-s * 4, -s * 4, s * 8, s * 8); }

/// What drifts by while it is light, and after dark if that is something else.
export function air(light, dark = light) { blowing = [light, dark]; blow(night ? dark : light); }
function blow(name) {
  const kind = kinds[name]; cancelAnimationFrame(going); going = 0; const w = innerWidth, h = innerHeight, q = Math.min(2, devicePixelRatio);
  canvas.width = w * q; canvas.height = h * q; pen.setTransform(q, 0, 0, q, 0, 0); shine = !!kind?.glows;
  if (!kind || still.matches) return;
  const any = ([a, b]) => mix(a, b, Math.random());
  const bits = [...Array(kind.few ? kind.many : Math.round(kind.many * clamp(w / 1200, .4, 1.3)))].map((_, n) => ({ n, x: Math.random() * w, y: Math.random() * h, s: any(kind.size), v: any(kind.fall), p: Math.random() * 7, a: .55 + Math.random() * .45, r: Math.random() * 7 }));
  let lastY = scrollY, t0 = performance.now();
  const go = now => {
    going = requestAnimationFrame(go); if (document.hidden) { t0 = now; return; }
    const dt = Math.min(.05, (now - t0) / 1000); t0 = now; const moved = scrollY - lastY; lastY = scrollY;
    pen.clearRect(0, 0, w, h);
    for (const b of bits) {
      if (night && !shine && b.n % 3) continue; // a quiet night: fewer of them, so they don't get between the words
      b.y += b.v * dt - (kind.few ? 0 : moved * (.12 + b.s * .02)); b.p += dt; if (b.y > h + 20) { b.y -= h + 40; b.x = Math.random() * w; } if (b.y < -20) { b.y += h + 40; b.x = Math.random() * w; }
      pen.save(); pen.translate(b.x + Math.sin(b.p * .8) * kind.sway, b.y); if (night && !shine) pen.scale(.6, .6); if (kind.turn) { pen.rotate(b.r + b.p * .9); pen.scale(1, .5 + .5 * Math.sin(b.p * 1.7)); } kind.draw(b); pen.restore();
    }
  };
  going = requestAnimationFrame(go);
}
// Tonight's stars, always the same ones.
{ let s = 11; const roll = () => (s = (s * 16807) % 2147483647) / 2147483647; stars.style.backgroundImage = [...Array(46)].map(() => { const r = .5 + roll() * .9; return `radial-gradient(circle at ${(roll() * 100).toFixed(1)}% ${(roll() * 74).toFixed(1)}%, rgb(255 255 255 / ${(.25 + roll() * .45).toFixed(2)}) ${r.toFixed(1)}px, transparent ${(r + .7).toFixed(1)}px)`; }).join(); }

layout(); air(world.air, world.dark);
addEventListener('scroll', paint, { passive: true });
let wide = innerWidth; addEventListener('resize', () => { layout(); if (innerWidth !== wide) { wide = innerWidth; air(world.air, world.dark); } });
new ResizeObserver(layout).observe(document.body);
still.addEventListener('change', () => air(world.air, world.dark));
