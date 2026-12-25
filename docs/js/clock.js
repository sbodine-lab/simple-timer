// The timer's face, drawn the way the app draws it (Sources/Backgrounds.swift). It is a picture 96 high, so it is sharp at any size.
import { pairs, weeks, looks } from './spoilers.js';

const NS = 'http://www.w3.org/2000/svg', mixed = (a, b, k) => '#' + [16, 8, 0].map(s => Math.round((a >> s & 255) * (1 - k) + (b >> s & 255) * k).toString(16).padStart(2, '0')).join('');
const hex = v => '#' + v.toString(16).padStart(6, '0');
/// left: the time that is left. tray: what it lies on. end: when time is up. ink: the words, white unless it says so.
export const themes = {
  classic: { name: 'Classic', end: 0xd92020 },
  snow: { name: 'Snow', left: 0xe8e9eb, tray: 0xffffff, end: 0xfa4761, ink: 0x1d1d1f },
  ink: { name: 'Ink', left: 0x4a4a4e, tray: 0x161617, end: 0x4a4a4e },
  tide: { name: 'Tide', tray: 0x12303f, end: 0xd9583f, own: 'tide' },
  horizon: { name: 'Horizon', tray: 0x7c83bc, end: 0xc9563f, own: 'horizon' },
  clay: { name: 'Clay', left: 0xefb59a, tray: 0xfaf3ec, end: 0xc9543a, ink: 0x43261c },
  matcha: { name: 'Matcha', left: 0xbfd09e, tray: 0xf6f6ec, end: 0x5d8040, ink: 0x2c3a22 },
  christmas: { name: 'Christmas', left: 0xb5303a, tray: 0x153f2e, end: 0xb5303a },
  aurora: { name: 'Aurora', left: 0x2c9c80, to: 0x4c5db4, tray: 0x111a3a, end: 0x7446b0 },
  moonlight: { name: 'Moonlight', tray: 0x23264f, end: 0xc2604a, own: 'moon' },
  citrus: { name: 'Citrus', left: 0xffd566, tray: 0xfffae8, end: 0xd9691a, ink: 0x4a3208 },
  melon: { name: 'Melon', left: 0xfb908e, tray: 0xfff6f3, end: 0xdb4a58, ink: 0x43121c, rind: 0x4c9a55 },
  blossom: { name: 'Blossom', left: 0xf6c3cf, tray: 0xfdf5f6, end: 0xd4527a, ink: 0x4a2433 },
  lavender: { name: 'Lavender', left: 0xd0c3ec, tray: 0xf8f6fd, end: 0x7d62be, ink: 0x33274f },
  cobalt: { name: 'Cobalt', left: 0x2f5fe3, tray: 0x152457, end: 0xe0553f },
  cloud: { name: 'Cloud', left: 0xbfd8ec, tray: 0xf5fafd, end: 0x3d7cb0, ink: 0x1e3448 },
  ...looks,
};
export const always = ['classic', 'snow', 'ink', 'tide', 'horizon', 'clay', 'matcha', 'christmas'];
/// This week's two. They change every Monday at four in the morning.
export function weekly(date) {
  const d = new Date(date - 4 * 36e5); d.setDate(d.getDate() - (d.getDay() + 6) % 7);
  return pairs[weeks[d.getMonth()][(Math.ceil(d.getDate() / 7) + 1) % 2]];
}

function hsb(h, s, b) { const f = n => { const k = (n + h * 6) % 6; return Math.round((b - b * s * Math.max(0, Math.min(k, 4 - k, 1))) * 255); }; return (f(5) << 16) + (f(3) << 8) + f(1); }
/// The app writes in San Francisco Rounded. Safari has it; elsewhere a round outline on the plain one comes close.
const round = (() => { const c = document.createElement('canvas').getContext('2d'), w = f => { c.font = `700 100px ${f}`; return c.measureText('19 min').width; }; return Math.abs(w('ui-rounded, monospace') - w('monospace')) > 1 && w('ui-rounded, system-ui') !== w('system-ui'); })();
/// Once round the words at an even pace, clockwise from the top.
const ways = {};
function orbit(W, gone) {
  const way = ways[W] ||= (() => {
    const at = t => { const c = Math.sin(t * 2 * Math.PI), s = Math.cos(t * 2 * Math.PI), f = (v, r) => r * Math.abs(v) ** .62 * Math.sign(v); return [W / 2 + f(c, W / 2 - 10.1), 48 - f(s, 37.9)]; };
    let far = 0, last = at(0); return Array.from({ length: 721 }, (_, i) => { const p = at(i / 720); far += Math.hypot(p[0] - last[0], p[1] - last[1]); last = p; return [...p, far]; });
  })();
  const want = way[720][2] * gone; return way.find(p => p[2] >= want) || way[720];
}
let count = 0;

export class Clock {
  /// `wide` is the width when it is 96 high: 230 in the app.
  constructor({ theme = 'classic', part = .73, text = '19 min', aim = '', over = false, wide = 230 } = {}) {
    const n = ++count, make = (tag, at, to = this.svg) => { const e = document.createElementNS(NS, tag); for (const k in at) e.setAttribute(k, at[k]); to.append(e); return e; };
    this.el = document.createElement('div'); this.el.className = 'face'; this.wide = wide;
    this.svg = make('svg', { viewBox: `0 0 ${wide} 96`, 'aria-hidden': 'true' }, this.el);
    const defs = make('defs', {}), fade = (id, stops, more = { x1: 0, y1: 0, x2: 0, y2: 1 }) => { const g = make('linearGradient', { id: id + n, ...more }, defs); stops.forEach(([o, c, a]) => make('stop', { offset: o, 'stop-color': c, 'stop-opacity': a ?? 1 }, g)); return g; };
    fade('warm', [[0, '#d55f2b', .38], [1, '#d55f2b', 0]], { x1: 0, y1: 0, x2: 1, y2: 0 });
    make('rect', { width: wide, height: 96, rx: 18 }, make('clipPath', { id: 'edge' + n }, defs));
    fade('sheen', [[0, '#fff', .11], [.55, '#fff', 0], [.55, '#000', 0], [1, '#000', .12]]); fade('deep', [[0, '#000', .3], [1, '#000', 0]]);
    fade('cast', [[0, '#000', .3], [1, '#000', 0]], { x1: 0, y1: 0, x2: 1, y2: 0 }); fade('glint', [[0, '#fff', 0], [.5, '#fff', 1], [1, '#fff', 0]], { x1: 0, y1: 0, x2: 1, y2: 0 });
    this.glow = fade('glow', [[0, '#2c9c80'], [1, '#4c5db4']], { x1: 0, y1: 0, x2: wide, y2: 0, gradientUnits: 'userSpaceOnUse' });
    const g = make('g', { 'clip-path': `url(#edge${n})` });
    this.tray = make('rect', { width: wide, height: 96 }, g);
    this.bar = make('rect', { height: 96 }, g); this.rind = make('rect', { height: 96, width: 5.8 }, g); this.sun = make('circle', {}, g); this.own = make('path', {}, g);
    this.solid = make('g', {}, g);
    this.hollow = make('rect', { height: 12, fill: `url(#deep${n})` }, this.solid); this.cast = make('rect', { height: 96, width: 9, fill: `url(#cast${n})` }, this.solid); this.brink = make('rect', { height: 96, width: 1, fill: '#fff', opacity: .34 }, this.solid);
    make('rect', { width: wide, height: 96, fill: `url(#sheen${n})` }, this.solid); make('rect', { x: 12, y: 1, width: wide - 24, height: 1, fill: `url(#glint${n})`, opacity: .42 }, this.solid);
    this.rim = make('rect', { x: .5, y: .5, width: wide - 1, height: 95, rx: 17.5, fill: 'none' });
    const type = { 'text-anchor': 'middle', 'font-family': 'ui-rounded, "SF Pro Rounded", -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif' };
    this.time = make('text', { ...type, x: wide / 2, 'font-size': 55, 'font-weight': round ? 700 : 640, 'letter-spacing': round ? 0 : -.2, 'stroke-linejoin': 'round', 'stroke-width': round ? 0 : 2, 'paint-order': 'stroke' });
    this.top = make('text', { ...type, x: wide / 2, y: 16, 'font-size': 11, 'font-weight': 640, opacity: .85 });
    this.n = n; this.now = { theme, part, text, aim, over }; this.draw();
  }
  /// Any of theme, part (0 to 1 of the time left), text, aim, over.
  set(what) { Object.assign(this.now, what); this.draw(); return this; }
  draw() {
    const { theme, part, text, aim, over } = this.now, t = themes[theme] || themes.classic, W = this.wide, w = W * part, at = (e, o) => { for (const k in o) e.setAttribute(k, o[k]); }, gone = 1 - part;
    const classic = theme === 'classic' || !themes[theme], ink = over ? hex(t.last ?? 0xffffff) : t.ink ? hex(t.ink) : '#fff', color = classic ? hsb(over ? 0 : .34 * part, over ? .85 : .78, over ? .85 : .74) : 0;
    at(this.tray, { fill: over ? classic ? hex(color) : hex(t.end) : classic ? mixed(color, 0, .38) : hex(t.tray) });
    const nose = t.own === 'comet' ? Math.min(48, w) : 0;
    at(this.bar, { x: -nose, width: w + nose, rx: nose, ry: nose && 48, fill: classic ? hex(color) : t.to ? `url(#glow${this.n})` : hex(t.left || 0), visibility: over || !classic && !t.left ? 'hidden' : 'visible' });
    if (t.to) { at(this.glow, { x2: t.own ? Math.max(1, w) : W }); at(this.glow.firstChild, { 'stop-color': hex(t.left) }); at(this.glow.lastChild, { 'stop-color': hex(t.to) }); }
    at(this.rind, { x: w - 5.8, fill: hex(t.rind || 0), visibility: t.rind && !over ? 'visible' : 'hidden' });
    at(this.solid, { visibility: classic ? 'visible' : 'hidden' });
    if (classic) for (const e of [this.hollow, this.cast, this.brink]) at(e, { x: e === this.brink ? w - 1 : w, visibility: over || W - w < 1 ? 'hidden' : 'visible', ...(e === this.hollow ? { width: Math.max(0, W - w) } : {}) });
    at(this.sun, { visibility: (t.own === 'horizon' || t.own === 'orbit') && !over ? 'visible' : 'hidden' }); at(this.own, { visibility: t.own && t.own !== 'orbit' && !over ? 'visible' : 'hidden', stroke: 'none' });
    if (t.own === 'tide' && !over) { const y = 96 * (1 - .03 - .9 * part); let d = `M0 96V${y}`; for (let i = 1; i <= 24; i++) d += `L${W * i / 24} ${y - 2.9 * Math.sin(i / 24 * 2 * Math.PI)}`; at(this.own, { d: d + `V96Z`, fill: '#1f7488' }); }
    if (t.own === 'horizon' && !over) {
      const wide = 38.4, land = 23, up = land - wide * .55 + 59.5 * Math.sin(Math.PI * (.25 + .75 * gone));
      at(this.tray, { fill: gone < .6 ? mixed(0x7c83bc, 0x8a6aa6, gone / .6) : mixed(0x8a6aa6, 0x3a2f63, (gone - .6) / .4) });
      at(this.sun, { cx: W * (.88 - .72 * gone), cy: 96 - up, r: wide / 2, fill: mixed(0xcfa0b0, 0xe0806e, gone) }); at(this.own, { d: `M0 ${96 - land}H${W}V96H0Z`, fill: mixed(0x54568f, 0x231c45, gone) });
    }
    if (t.own === 'moon' && !over) { const cx = W - 31.7, cy = 35.5, r = 22, k = 2 * part - 1; at(this.own, { d: `M${cx} ${cy - r}A${r} ${r} 0 0 0 ${cx} ${cy + r}A${Math.abs(r * k)} ${r} 0 0 ${k > 0 ? 0 : 1} ${cx} ${cy - r}Z`, fill: '#898dbe' }); }
    if (t.own === 'ring' && !over) { const r = Math.max(.1, W * gone); at(this.own, { d: `M${W - r} 48A${r} ${r} 0 1 1 ${W + r} 48A${r} ${r} 0 1 1 ${W - r} 48Z`, fill: hex(t.still), stroke: '#c6d8df', 'stroke-width': 4.8 }); }
    if (t.own === 'shore' && !over) { let d = 'M-96 192V-96'; for (let i = 0; i <= 32; i++) d += `L${w - 4.8 * Math.sin(i / 16 * Math.PI)} ${3 * i}`; at(this.own, { d: d + 'L-96 192Z', fill: hex(t.still), stroke: '#f7fcfa', 'stroke-width': 4.8 }); }
    if (t.own === 'ember' && !over) at(this.own, { d: `M${w} 0h40v96h-40Z`, fill: `url(#warm${this.n})` });
    if (t.own === 'comet' && !over) at(this.own, { d: `M${w - nose} 0A${nose} 48 0 0 1 ${w - nose} 96H${w - nose - 4.8}A${nose} 48 0 0 0 ${w - nose - 4.8} 0Z`, fill: '#6cabf2' });
    if (t.own === 'orbit' && !over) { const [x, y] = orbit(W, gone); at(this.sun, { cx: x, cy: y, r: 7.2, fill: '#dc7a42' }); }
    at(this.rim, classic ? { stroke: '#fff', 'stroke-opacity': .18, 'stroke-width': 1.5 } : t.ink && !over ? { stroke: '#000', 'stroke-opacity': .07, 'stroke-width': 1 } : { stroke: 'none' });
    if (this.time.textContent !== text) this.time.textContent = text;
    const long = Math.min(1, (W - 40) / (text.length * 28)); at(this.time, { 'font-size': 55 * long, y: 48 + 19.6 * long + (aim ? 3 : 0), fill: ink, stroke: ink, style: ink === '#fff' ? 'filter:drop-shadow(0 1px 1px rgb(0 0 0/.3))' : '' });
    if (this.top.textContent !== aim) this.top.textContent = aim.length > 34 ? aim.slice(0, 33).trim() + '…' : aim; at(this.top, { fill: ink });
  }
}
