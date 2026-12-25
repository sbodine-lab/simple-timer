// Next month's town under a sheet. You can try to look. Pip is quicker.
// The sheet is a real piece of cloth: points on threads that hang, fold and fall, over bumps that mean nothing.
import { Ball, clamp, mix, smooth, still, wake } from './ball.js';

// The town's own camera: how a spot in its world gets to the screen, right and down. x goes right and forward, y back, z up.
const right = (x, y) => .866 * x + .5 * y, down = (x, y, z) => .227 * x - .393 * y - .891 * z;
const LEFT = 12.4, TOP = 8.6, WIDE = 24.8, HIGH = 15;             // the canvas, round the middle of the island

/// Which side the low sun is on: -1 is the left, 1 the right.
const SUN = 1;

// MARK: Colors

const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255), blend = (a, b, k) => a.map((v, i) => mix(v, b[i], k)), css = (c, a = 1) => `rgb(${c.map(v => Math.round(v * 255)).join(' ')} / ${a})`;
/// The same color as light: clear and bright, however pale or dark it was. `turn` goes a little further round the wheel.
function light(hex, l, turn = 0) {
  const c = rgb(hex), hi = Math.max(...c), lo = Math.min(...c), d = hi - lo; if (d < .02) return [l, l, l];
  const h = hi === c[0] ? (c[1] - c[2]) / d + 6 : hi === c[1] ? (c[2] - c[0]) / d + 2 : (c[0] - c[1]) / d + 4, s = .92, a = s * Math.min(l, 1 - l);
  return [0, 8, 4].map(n => { const k = (n + h * 2 + turn * 12) % 12; return l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)); });
}

// MARK: What the sheet lies on

const CELLS = 96, SPAN = 9.6;
class Land {
  constructor(seed) {
    let s = seed * 7919 + 17; const roll = () => (s = s * 16807 % 2147483647) / 2147483647; for (let i = 0; i < 5; i++) roll();
    const flip = roll() < .5 ? -1 : 1, any = (a, b) => mix(a, b, roll()), some = () => roll() < .5 ? 'box' : 'round';
    this.home = { x: .3 * flip, y: -.7 };
    // Across, back, how wide, how high. The first one is his.
    const bumps = [[this.home.x, this.home.y, 1.75, 2.1, 'box'], [-3.9 * flip, 3.2, any(1.3, 1.6), any(3.1, 3.7) * (flip < 0 ? .76 : 1), some()], [3.6 * flip, 3.7, any(1.4, 1.8), any(2.4, 3), 'round'], [-3.9 * flip, -1, any(1, 1.3), any(1.5, 2), some()], [-2.7 * flip, -4.3, any(1, 1.25), any(1, 1.4), 'box'],
      [3.7 * flip, -.4, any(.9, 1.2), any(1.7, 2.2), some()], [3.4 * flip, -4, any(1.2, 1.5), any(1.1, 1.5), 'round'], [.1 * flip, 4.1, any(1, 1.3), any(2.6, 3.3), 'box'], [.6 * flip, -4.6, .7, any(.6, .8), 'round']];
    let z = new Float32Array(CELLS * CELLS);
    for (let j = 0; j < CELLS; j++) for (let i = 0; i < CELLS; i++) {
      const x = (i / (CELLS - 1) * 2 - 1) * SPAN, y = (j / (CELLS - 1) * 2 - 1) * SPAN, out = Math.hypot(Math.max(Math.abs(x) - 4.75, 0), Math.max(Math.abs(y) - 4.75, 0)) - 1.9; let h = mix(-.14, -.52, smooth(out, -.1, .3));
      for (const [a, b, r, up, kind] of bumps) { const u = Math.abs(x - a) / r, w = Math.abs(y - b) / r, d = kind === 'box' ? (u ** 5 + w ** 5) ** .2 : Math.hypot(u, w); h = Math.max(h, kind === 'box' ? up * smooth(1.12 - d, 0, .24) : up * Math.sqrt(Math.max(0, 1 - d ** 2.6))); }
      z[j * CELLS + i] = h;
    }
    for (let n = 0; n < 2; n++) { const b = z.slice(); for (let j = 1; j < CELLS - 1; j++) for (let i = 1; i < CELLS - 1; i++) { const k = j * CELLS + i; b[k] = (z[k] * 4 + (z[k - 1] + z[k + 1] + z[k - CELLS] + z[k + CELLS]) * 2 + z[k - CELLS - 1] + z[k - CELLS + 1] + z[k + CELLS - 1] + z[k + CELLS + 1]) / 16; } z = b; }
    this.z = z;
  }
  at(x, y, z = this.z) { const a = clamp((x / SPAN + 1) / 2 * (CELLS - 1), 0, CELLS - 1.001), b = clamp((y / SPAN + 1) / 2 * (CELLS - 1), 0, CELLS - 1.001), i = a | 0, j = b | 0, u = a - i, v = b - j, k = j * CELLS + i; return (z[k] * (1 - u) + z[k + 1] * u) * (1 - v) + (z[k + CELLS] * (1 - u) + z[k + CELLS + 1] * u) * v; }
  /// Where the foot of a ball this big stands.
  under(x, y, r) { let top = -9; for (let q = 0; q <= 3; q++) for (let n = q ? 8 : 1, i = 0; i < n; i++) { const d = q / 3 * r * .95, a = i / n * 6.283 + q; top = Math.max(top, this.at(x + Math.cos(a) * d, y + Math.sin(a) * d) + Math.sqrt(r * r - d * d) - r); } return top; }
}

// MARK: The cloth

const HALF = 8.5;
class Cloth {
  constructor(n, land) {
    this.n = n; this.land = land; const all = n * n, p = this.p = new Float32Array(all * 3), gap = 2 * HALF / (n - 1); this.gap = gap;
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const k = (j * n + i) * 3; p[k] = -HALF + i * gap; p[k + 1] = -HALF + j * gap; p[k + 2] = 4.2 + Math.sin(i * 1.3 + j * .7) * .05; }
    this.q = p.slice(); this.free = new Float32Array(all).fill(1);
    const a = [], b = [], l = [], s = [], tie = (i, j, x, y, k) => { if (x < 0 || y < 0 || x >= n || y >= n) return; a.push(j * n + i); b.push(y * n + x); l.push(Math.hypot(x - i, y - j) * gap); s.push(k); };
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { tie(i, j, i + 1, j, 1); tie(i, j, i, j + 1, 1); tie(i, j, i + 1, j + 1, .5); tie(i, j, i - 1, j + 1, .5); }
    this.main = a.length; for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { tie(i, j, i + 2, j, .2); tie(i, j, i, j + 2, .2); }
    this.a = new Uint16Array(a); this.b = new Uint16Array(b); this.l = new Float32Array(l); this.s = new Float32Array(s);
    this.ball = null; this.pins = []; this.quiet = this.calm = this.loose = 0; this.rim = Float32Array.from({ length: all }, (_, k) => { const i = k % n, j = k / n | 0, d = Math.min(i, j, n - 1 - i, n - 1 - j); return d < 4 ? 1.8 - d * .2 : 1; });
  }
  /// Lies the way a coarser one does.
  like(o) {
    const { p, n } = this; for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const a = Math.min(i / (n - 1) * (o.n - 1), o.n - 1.001), b = Math.min(j / (n - 1) * (o.n - 1), o.n - 1.001), x = a | 0, y = b | 0, u = a - x, v = b - y, k = (y * o.n + x) * 3, m = o.n * 3; for (let d = 0; d < 3; d++) p[(j * n + i) * 3 + d] = mix(mix(o.p[k + d], o.p[k + 3 + d], u), mix(o.p[k + m + d], o.p[k + m + 3 + d], u), v); }
    this.q.set(p); this.stir();
  }
  /// A sixtieth of a second.
  step() {
    const { p, q, free, a, b, l, s, main } = this, n = p.length, keep = mix(.982, .55, smooth(++this.calm, 70, 150));
    for (let k = 0, i = 0; k < n; k += 3, i++) { if (!free[i]) continue; for (let d = 0; d < 3; d++) { const v = (p[k + d] - q[k + d]) * keep; q[k + d] = p[k + d]; p[k + d] += v; } p[k + 2] -= .0052; }
    for (let turn = 0; turn < 8; turn++) {
      for (const g of this.pins) { p[g.k] = g.x; p[g.k + 1] = g.y; p[g.k + 2] = g.z; }
      for (let c = 0, all = turn % 2 ? a.length : main; c < all; c++) {
        const i = a[c] * 3, j = b[c] * 3, x = p[j] - p[i], y = p[j + 1] - p[i + 1], z = p[j + 2] - p[i + 2], d = Math.sqrt(x * x + y * y + z * z) || 1e-6, off = (d - l[c]) / d * (d > l[c] ? s[c] : s[c] * .35), f = free[a[c]], g = free[b[c]], w = f + g; if (!w) continue;
        const m = off * f / w, o = off * g / w; p[i] += x * m; p[i + 1] += y * m; p[i + 2] += z * m; p[j] -= x * o; p[j + 1] -= y * o; p[j + 2] -= z * o;
      }
      if (turn % 4 === 3) this.touch();
    }
    let most = 0;
    // It remembers how it lay and finds its way back there, the hem first, so no wrinkle stays.
    if (this.lay) for (let k = 0, held = this.pins.length, m = held ? .004 : .03 + .1 * smooth(++this.loose, 10, 45), up = held ? 2 : 3; k < n; k += 3) if (free[k / 3]) for (let d = 0; d < up; d++) { const by = (this.lay[k + d] - p[k + d]) * m * (held ? 1 : this.rim[k / 3]); p[k + d] += by; q[k + d] += by; if (Math.abs(by) > most) most = Math.abs(by); }
    for (let k = 0; k < n; k += 3) { const v = Math.abs(p[k] - q[k]) + Math.abs(p[k + 1] - q[k + 1]) + Math.abs(p[k + 2] - q[k + 2]); if (v > most) most = v; }
    this.quiet = most < .0016 || this.calm > 190 ? this.quiet + 1 : 0;
  }
  touch() {
    const { p, q, land, ball: o } = this;
    for (let k = 0; k < p.length; k += 3) {
      if (o) {
        const x = p[k] - o.x, y = p[k + 1] - o.y, d = x * x + y * y, r = o.r + .05;
        if (d < r * r) {
          if (o.under) { const top = o.z + Math.sqrt(r * r - d); if (p[k + 2] < top) { p[k + 2] = Math.min(top, p[k + 2] + .42); q[k + 2] = p[k + 2]; } }
          else { const top = o.z - Math.sqrt(r * r - d); if (p[k + 2] > top) { p[k + 2] = Math.max(top, p[k + 2] - .7); q[k + 2] = p[k + 2]; } }
        }
      }
      const h = land.at(p[k], p[k + 1]) + .07;
      if (p[k + 2] < h) { p[k + 2] = h; q[k + 2] += (h - q[k + 2]) * .9; q[k] += (p[k] - q[k]) * .55; q[k + 1] += (p[k + 1] - q[k + 1]) * .55; }
    }
  }
  /// Air pushed out from under it.
  puff(x, y, much) { const { p, q } = this; for (let k = 0; k < p.length; k += 3) { const a = p[k] - x, b = p[k + 1] - y, d = Math.hypot(a, b) || 1, w = much * Math.exp(-(((d - 2.1) / 1.5) ** 2)); q[k + 2] -= w; q[k] -= a / d * w * .25; q[k + 1] -= b / d * w * .25; } this.quiet = this.calm = 0; }
  stir() { this.quiet = this.calm = 0; }
  hold(i, reach) {
    const { p, n, gap } = this, at = i * 3, list = []; for (let j = 0; j < n * n; j++) { const d = Math.hypot(j % n - i % n, (j / n | 0) - (i / n | 0)) * gap; if (d < reach) { list.push({ k: j * 3, dx: p[j * 3] - p[at], dy: p[j * 3 + 1] - p[at + 1], dz: p[j * 3 + 2] - p[at + 2] }); this.free[j] = 0; } } this.pins = this.pins.concat(list); return list;
  }
  letGo(list) { for (const g of list) { this.free[g.k / 3] = 1; for (let d = 0; d < 3; d++) this.q[g.k + d] = this.p[g.k + d]; } this.pins = this.pins.filter(g => !list.includes(g)); this.loose = 0; this.stir(); }
}

// MARK: Drawing it

class Drawing {
  constructor(canvas, n) {
    const g = this.g = canvas.getContext('webgl', { alpha: true, antialias: true, premultipliedAlpha: true, powerPreference: 'low-power' }); this.canvas = canvas; this.n = n; if (!g) return;
    const make = (kind, text) => { const s = g.createShader(kind); g.shaderSource(s, text); g.compileShader(s); if (!g.getShaderParameter(s, g.COMPILE_STATUS)) console.error(g.getShaderInfoLog(s)); return s; };
    const o = this.o = g.createProgram();
    g.attachShader(o, make(g.VERTEX_SHADER, `attribute vec3 p; attribute vec4 m; attribute vec2 t; varying vec3 at, nn; varying vec2 uv; varying float dip;
      void main() { at = p; nn = m.xyz; dip = m.w; uv = t; float x = .866 * p.x + .5 * p.y, y = -.227 * p.x + .393 * p.y + .891 * p.z, d = .4455 * p.x - .7716 * p.y + .4538 * p.z;
        gl_Position = vec4((x + ${LEFT.toFixed(2)}) / ${(WIDE / 2).toFixed(2)} - 1., 1. - (${TOP.toFixed(2)} - y) / ${(HIGH / 2).toFixed(2)}, -d / 24., 1.); }`));
    g.attachShader(o, make(g.FRAGMENT_SHADER, `precision highp float; varying vec3 at, nn; varying vec2 uv; varying float dip;
      uniform vec4 ball; uniform float under, lit, seen, open; uniform vec3 c0, c1, c2; uniform vec2 g0, g1, g2; uniform vec3 gate;
      const vec3 fwd = vec3(.4455, -.7716, .4538), rgt = vec3(.866, .5, 0.), up = vec3(-.227, .393, .891);
      void main() {
        vec3 n = normalize(nn); float face = dot(n, fwd);
        if (under > .5) { vec2 s = vec2(dot(at - ball.xyz, rgt), dot(at - ball.xyz, up)); float q = ball.w * ball.w - dot(s, s); if (q > 0. && dot(at - ball.xyz, fwd) < .2 * sqrt(q)) discard; }
        bool back = !gl_FrontFacing && face < -.16; if (back) n = -n; face = abs(face);
        vec3 key = normalize(rgt * ${(SUN * .78).toFixed(2)} + up * .46 + fwd * .42);
        float l = clamp((dot(n, key) + .36) / 1.2, 0., 1.), fill = clamp(dot(n, normalize(rgt * .8 + up * .3 + fwd * .5)), 0., 1.);
        float hollow = clamp(1. - dip * 1.5, .62, 1.1), low = smoothstep(-.8, 1.2, at.z);
        vec2 e = min(uv, 1. - uv); float edge = min(e.x, e.y);                                  // woven stripes, like a good kitchen cloth
        vec2 w = abs(fract(uv * 11. + .5) - .5) / 11.; float check = max(1. - smoothstep(.0028, .0044, w.x), 1. - smoothstep(.0028, .0044, w.y)) * step(.085, edge);
        float band = (smoothstep(.040, .0425, edge) - smoothstep(.062, .0645, edge)) * .8 + (smoothstep(.0705, .0725, edge) - smoothstep(.077, .079, edge)) * .8;
        vec3 cloth = mix(vec3(1., .988, .978), vec3(1., .44, .48), band); cloth = mix(cloth, vec3(1., .70, .70), check * .34); vec3 shade = vec3(.70, .60, .70);
        vec3 c = cloth * mix(shade, vec3(1.035, 1.018, .995), smoothstep(0., 1., l * 1.02 + fill * .12)); c *= mix(.95, 1., low) * mix(vec3(.93, .86, .88), vec3(1.), hollow);
        float along = e.x < e.y ? uv.y : uv.x, seam = smoothstep(.0035, .0, abs(edge - .021)); c *= 1. - seam * .13 * step(.35, fract(along * 74.)); c = mix(c, vec3(1., .99, .975), .62 * smoothstep(.021, .017, edge));
        c *= 1. + .012 * sin(uv.x * 900.) * sin(uv.y * 900.);
        vec3 glow = c0 * exp(-dot(at.xy - g0, at.xy - g0) * .17) + c1 * exp(-dot(at.xy - g1, at.xy - g1) * .15) + c2 * exp(-dot(at.xy - g2, at.xy - g2) * .17); float door = gate.z * exp(-dot(at.xy - gate.xy, at.xy - gate.xy) * .16); float a = clamp(max(glow.r, max(glow.g, glow.b)), 0., 1.);
        vec3 hue = (glow + c0 * .04) / (a + .04); c = mix(c, hue * mix(.9, 1.06, l), a * lit * (.55 + .45 * smoothstep(.95, .3, face))); c = mix(c, mix(hue, vec3(1.), .25), door * .62);
        if (back) c = mix(c * vec3(.86, .88, .93), mix(hue, vec3(1.), .5), .75 * open * smoothstep(2.6, .9, at.z));
        if (under < .5 && seen > .5) { vec2 d = at.xy - ball.xy - vec2(.25, -.1); float h = max(0., ball.z - ball.w - at.z); c *= 1. - .46 * exp(-dot(d, d) / (ball.w * ball.w) * 1.5) * smoothstep(2.4, 0., h); }
        gl_FragColor = vec4(c, 1.);
      }`));
    g.bindAttribLocation(o, 0, 'p'); g.linkProgram(o); g.useProgram(o); this.at = n => this[n] ??= g.getUniformLocation(o, n);
    const uv = new Float32Array(n * n * 2), tri = new Uint16Array((n - 1) * (n - 1) * 6); let k = 0;
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { uv.set([i / (n - 1), j / (n - 1)], (j * n + i) * 2); if (i < n - 1 && j < n - 1) { const a = j * n + i; tri.set((i + j) % 2 ? [a, a + 1, a + n, a + 1, a + n + 1, a + n] : [a, a + 1, a + n + 1, a, a + n + 1, a + n], k); k += 6; } }
    this.count = k; const bind = (name, size, data, how) => { const b = g.createBuffer(), l = g.getAttribLocation(o, name); g.bindBuffer(g.ARRAY_BUFFER, b); g.bufferData(g.ARRAY_BUFFER, data, how); g.enableVertexAttribArray(l); g.vertexAttribPointer(l, size, g.FLOAT, false, 0, 0); return b; };
    this.m = new Float32Array(n * n * 4); bind('t', 2, uv, g.STATIC_DRAW); this.bp = bind('p', 3, new Float32Array(n * n * 3), g.DYNAMIC_DRAW); this.bm = bind('m', 4, this.m, g.DYNAMIC_DRAW);
    g.bindBuffer(g.ELEMENT_ARRAY_BUFFER, g.createBuffer()); g.bufferData(g.ELEMENT_ARRAY_BUFFER, tri, g.STATIC_DRAW); g.enable(g.DEPTH_TEST); g.clearColor(0, 0, 0, 0);
  }
  /// Without WebGL: the same cloth, plainly drawn, square by square from the back.
  plain(p) {
    const { n, canvas } = this, c = canvas.getContext('2d'), u = canvas.width / WIDE, all = []; if (!c) return; c.clearRect(0, 0, canvas.width, canvas.height); c.lineWidth = 1;
    for (let j = 0; j < n - 1; j++) for (let i = 0; i < n - 1; i++) { const a = (j * n + i) * 3, b = a + 3, d = a + n * 3; all.push([.4455 * p[a] - .7716 * p[a + 1] + .4538 * p[a + 2], a, b, d + 3, d, Math.min(i, j, n - 2 - i, n - 2 - j)]); }
    for (const [, a, b, e, d, rim] of all.sort((a, b) => a[0] - b[0])) {
      const x = (p[b + 1] - p[a + 1]) * (p[d + 2] - p[a + 2]) - (p[b + 2] - p[a + 2]) * (p[d + 1] - p[a + 1]), y = (p[b + 2] - p[a + 2]) * (p[d] - p[a]) - (p[b] - p[a]) * (p[d + 2] - p[a + 2]), z = (p[b] - p[a]) * (p[d + 1] - p[a + 1]) - (p[b + 1] - p[a + 1]) * (p[d] - p[a]), l = clamp((-.46 * x - .44 * y + .77 * z) / (Math.hypot(x, y, z) || 1), 0, 1);
      c.fillStyle = c.strokeStyle = css((rim === 2 ? [1, .5, .53] : [1, .985, .96]).map((v, i) => v * mix([.7, .75, .87][i], 1, l))); c.beginPath(); for (const k of [a, b, e, d]) c.lineTo((LEFT + right(p[k], p[k + 1])) * u, (TOP + down(p[k], p[k + 1], p[k + 2])) * u); c.closePath(); c.fill(); c.stroke();
    }
  }
  /// Which way it faces everywhere, and where it dips.
  shape(p) {
    const { n, m } = this;
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
      const k = (j * n + i), a = (j * n + Math.max(i - 1, 0)) * 3, b = (j * n + Math.min(i + 1, n - 1)) * 3, c = (Math.max(j - 1, 0) * n + i) * 3, d = (Math.min(j + 1, n - 1) * n + i) * 3;
      const ux = p[b] - p[a], uy = p[b + 1] - p[a + 1], uz = p[b + 2] - p[a + 2], vx = p[d] - p[c], vy = p[d + 1] - p[c + 1], vz = p[d + 2] - p[c + 2]; let x = uy * vz - uz * vy, y = uz * vx - ux * vz, z = ux * vy - uy * vx; const l = Math.hypot(x, y, z) || 1;
      m[k * 4] = x / l; m[k * 4 + 1] = y / l; m[k * 4 + 2] = z / l; m[k * 4 + 3] = (p[a + 2] + p[b + 2] + p[c + 2] + p[d + 2]) / 4 - p[k * 3 + 2];
    }
    const g = this.g; g.bindBuffer(g.ARRAY_BUFFER, this.bp); g.bufferSubData(g.ARRAY_BUFFER, 0, p); g.bindBuffer(g.ARRAY_BUFFER, this.bm); g.bufferSubData(g.ARRAY_BUFFER, 0, m);
  }
  paint({ ball, lit, open, gate, seen, colors, spots }) {
    const g = this.g; g.viewport(0, 0, this.canvas.width, this.canvas.height); g.clear(g.COLOR_BUFFER_BIT | g.DEPTH_BUFFER_BIT);
    g.uniform4f(this.at('ball'), ball.x, ball.y, ball.z, ball.r); g.uniform1f(this.at('under'), ball.under && seen ? 1 : 0); g.uniform1f(this.at('seen'), seen ? 1 : 0); g.uniform1f(this.at('lit'), lit); g.uniform1f(this.at('open'), open); g.uniform3f(this.at('gate'), ...gate, open);
    colors.forEach((c, i) => g.uniform3fv(this.at('c' + i), c)); spots.forEach((s, i) => g.uniform2fv(this.at('g' + i), s));
    g.drawElements(g.TRIANGLES, this.count, g.UNSIGNED_SHORT, 0);
  }
}

export default function (el, page) {
  const $ = q => el.querySelector(q), box = $('.next'), seat = $('.seat'), sheet = $('.sheet'), inside = $('.inside'), grip = $('.grip'), tag = $('.tag'), leak = $('.leak'), shape = $('.shape'), button = $('.peek');

  // MARK: The days

  const loaded = Date.now(), now = () => new Date(page.today.getTime() + Date.now() - loaded), next = (d, n) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n), month0 = page.worldOn(page.today).id;
  let opens = next(page.today, 1), began = next(page.today, 0); while (page.worldOn(opens).id === month0) opens = next(opens, 1); while (page.worldOn(next(began, -1)).id === month0) began = next(began, -1);
  const month = began.getMonth() + 1, coming = page.worldOn(opens), long = d => d.toLocaleDateString('en', { month: 'long', day: 'numeric' }), two = n => String(n).padStart(2, '0');
  $('.tag .hidden').textContent = `The next world opens on ${long(opens)}.`;
  let told = ''; function count() { const s = Math.max(0, Math.floor((opens - now()) / 1000)), d = Math.floor(s / 86400), t = `${d ? `${d} day${d > 1 ? 's' : ''} ` : ''}${two(Math.floor(s / 3600) % 24)}:${two(Math.floor(s / 60) % 60)}:${two(s % 60)}`; if (t !== told) $('.tag b').textContent = told = t; }
  const small = matchMedia('(max-width: 700px)').matches;

  // MARK: The pieces

  const land = new Land(month), cloth = new Cloth(small ? 40 : 50, land), rough = new Cloth(26, land), drawing = new Drawing(sheet, cloth.n), n = cloth.n;
  const colors = [light(coming.day[0], .66), light(coming.day[3], .72), light(coming.night[1], .74, .1)], spots = [[-3, -3.4], [3.6, -1.4], [.4, 3.6]];
  el.style.setProperty('--sun', SUN); leak.style.setProperty('--light', css(blend(colors[0], [1, 1, 1], .2), .7)); leak.style.setProperty('--light-hot', css(blend(colors[1], [1, 1, 1], .75), .85));
  const ball = new Ball({ mood: 'happy' }), rider = document.createElement('div'); rider.className = 'rider'; rider.append(ball.el); seat.append(rider);
  /// Where he stands, his foot on `z`. `under` is under the sheet.
  const pip = { x: land.home.x, y: land.home.y, z: 0, r: 1.3, under: false };
  let v = 30, r = 40, sx = 0, sy = 0, here = false, seen = false, ready = false, changed = true, time = 0, glow = .24, open = 0, gate = [0, -7];
  const foot = (x, y) => land.under(x, y, pip.r) + .07, screen = (x, y, z) => [(LEFT + right(x, y)) * v, (TOP + down(x, y, z)) * v];
  function fit() {
    v = box.clientWidth / WIDE; r = clamp(v * 1.32, 26, 72); pip.r = r / v; const q = Math.min(devicePixelRatio || 1, 2);
    pip.z = foot(pip.x, pip.y); const [x, y] = screen(land.home.x, land.home.y, foot(land.home.x, land.home.y) + pip.r); sx = x; sy = y;
    seat.style.setProperty('--d', `${r * 2}px`); seat.style.left = `${x - r}px`; seat.style.top = `${y - r}px`;
    for (const c of [sheet, inside]) { c.width = Math.round(WIDE * v * q); c.height = Math.round(HIGH * v * q); }
    under(inside.getContext('2d'), v * q); last = null; stand(); changed = true; measure(); wake(clockwork);
  }
  /// What there is to see below the sheet: the shore, and light.
  function under(p, u) {
    const slab = (out, round, z, fill) => { const s = 5.4 + out, i = s - round; p.beginPath(); for (let a = 0; a <= 64; a++) { const t = a / 64 * 2 * Math.PI, x = Math.cos(t), y = Math.sin(t), px = Math.sign(x) * i * (Math.abs(x) > 1e-6 ? 1 : 0) + x * round, py = Math.sign(y) * i * (Math.abs(y) > 1e-6 ? 1 : 0) + y * round; p.lineTo((LEFT + right(px, py)) * u, (TOP + down(px, py, z)) * u); } p.closePath(); p.fillStyle = fill; p.fill(); };
    p.clearRect(0, 0, inside.width, inside.height);
    slab(1.9, 2.3, -.5, 'rgb(255 253 247 / .75)');
    for (let i = 0; i <= 6; i++) slab(1.25, 1.9, -.5 + i * .043, '#d9cfc0'); slab(1.25, 1.9, -.24, '#f1e9db');
    for (let i = 0; i <= 26; i++) { const k = i / 26, near = blend(colors[0], colors[1], .5 + .5 * Math.sin(k * 3)), c = k < .45 ? blend(near, [1, 1, 1], smooth(k, 0, .45) * .7) : blend(blend(near, [1, 1, 1], .7), [1, 1, .97], smooth(k, .45, 1)); slab(1.1 - k * 3.4, Math.max(.6, 1.8 - k * 1.1), -.2, css(c)); }
    p.globalCompositeOperation = 'source-atop'; for (const [x, y, i, o] of [[-5.6, -5.8, 2, .75], [5.9, -5.7, 1, .5], [5.8, 1.5, 2, .7], [-1, -6.3, 1, .35]]) { const a = (LEFT + right(x, y)) * u, b = (TOP + down(x, y, -.2)) * u, f = p.createRadialGradient(a, b, 0, a, b, 3 * u); f.addColorStop(0, css(colors[i], o)); f.addColorStop(1, css(colors[i], 0)); p.fillStyle = f; p.fillRect(a - 3 * u, b - 3 * u, 6 * u, 6 * u); } p.globalCompositeOperation = 'source-over';
  }

  // MARK: Pip

  let last = null;
  function stand(turn = 1) {
    const [x, y] = screen(pip.x, pip.y, pip.z + pip.r);
    if (last && (x !== last[0] || y !== last[1])) { if (turn) ball.roll((x - last[0]) * turn, (y - last[1]) * turn); wake(ball); }
    last = [x, y]; const dx = x - sx, dy = y - sy; rider.style.transform = Math.abs(dx) + Math.abs(dy) > .05 ? `translate(${dx.toFixed(2)}px,${dy.toFixed(2)}px)` : 'none';
    seat.classList.toggle('under', pip.under); cloth.stir();
  }
  /// What he is doing, one step after another: how long, what, and what happens when it is done.
  let act = null, tries = 0;
  const play = steps => { act = { steps, t: 0, from: { ...pip } }; wake(clockwork); };
  function acting(dt) {
    while (act && dt > 0) {
      const a = act, s = a.steps[0]; if (!s) { act = null; ball.rides = false; return; }
      if (!a.t) { a.from = { ...pip }; s.start?.(); if (act !== a) return; }
      const long = wanted && s.short ? Math.min(s.long, Math.max(s.short, a.t + .001)) : s.long, left = long - a.t, use = Math.min(dt, left); a.t += use; dt -= use; s.do?.(clamp(a.t / s.long, 0, 1), a.from, use);
      if (a.t >= long - 1e-6) { s.end?.(); if (act === a) { a.steps.shift(); a.t = 0; } }
    }
  }
  const pause = (long, start) => ({ long, start }), rest = long => ({ long, spare: true }), free = () => { ball.rides = false; }, busy = () => { ball.rides = true; ball.w = [0, 0, 0]; };
  /// Through the air to a spot, `high` above the straight way there. `fall` is how hard he comes down.
  const jump = (to, high, long, { turn = 1, bend = v => smooth(v), end } = {}) => ({ long, start: busy, end: () => { free(); end?.(); }, do: (k, a) => { const [x, y, z] = to(), e = bend(k); pip.x = mix(a.x, x, e); pip.y = mix(a.y, y, e); pip.z = mix(a.z, z, e) + high * 4 * k * (1 - k); stand(turn); } });
  /// Over the sheet, up and down whatever is under it.
  const roll = (to, long, end) => ({ long, start: busy, end: () => { free(); end?.(); }, do: (k, a, dt) => { const [x, y] = to(), e = smooth(k); pip.x = mix(a.x, x, e); pip.y = mix(a.y, y, e); pip.z += (Math.max(foot(pip.x, pip.y), pip.z - 9 * dt) - pip.z) * Math.min(1, dt * 26); stand(); } });
  const flatLook = to => { ball.face('doubt'); const g = to || hand || [sx, sy + r * 6], [x, y] = screen(pip.x, pip.y, pip.z + pip.r); ball.look((g[0] - x) / 260, .45 + (g[1] - y) / 300); };
  function thump(much) { drop(); cloth.puff(pip.x, pip.y, .13 * much); ball.squash(9 * much); swing += (Math.random() < .5 ? -1 : 1) * 2.5 * much; flatLook(); }
  const home = () => [land.home.x, land.home.y, foot(land.home.x, land.home.y)];
  const back = () => [jump(home, 2.1, .58, { end: () => { ball.squash(5); cloth.puff(pip.x, pip.y, .03); ball.face('happy'); ball.look(0, 0); } })];
  /// The spot on the island's edge below where the sheet was taken up.
  function edge() { const g = grab || lastGrab, a = clamp(g.x, -6.1, 6.1), b = clamp(g.y, -6.1, 6.1); return g.side === 'right' ? [6.15, b] : g.side === 'front' ? [a, -6.15] : [a, b]; }
  const say = t => { $('[role=status]').textContent = ''; setTimeout(() => { $('[role=status]').textContent = t; }, 60); };
  /// He holds the hem up himself. `prop` is the piece of it over his head.
  let prop = null;
  const lower = () => { if (prop) { cloth.letGo(prop.pins); prop = null; } };
  function raise(i, x, y) { const p = cloth.p, k = i * 3; prop = { pins: cloth.hold(i, .8), k: 0, a: [p[k], p[k + 1], p[k + 2]], b: [x, y, pip.r * 2 + .75] }; }
  function lifting(k) { if (!prop) return; const [x, y, z] = prop.a.map((v, i) => mix(v, prop.b[i], smooth(k))); for (const o of prop.pins) { o.x = x + o.dx; o.y = y + o.dy; o.z = z + o.dz; } cloth.stir(); }
  const ways = [
    // He sees it, jumps over and lands on it. Once more, to be sure.
    () => { const [x, y] = edge(), z = () => foot(x, y); return [pause(.24, () => { ball.face('wow'); ball.look((x - pip.x) / 5, 1); ball.squash(4); }), jump(() => [x, y, z() + 3.1], 1.1, .36, { bend: k => 1 - (1 - k) ** 2 }), jump(() => [x, y, z()], 0, .1, { turn: 0, bend: k => k * k, end: () => thump(1.15) }),
      rest(.62), jump(() => [x, y, z()], .55, .26, { turn: 0, end: () => thump(.6) }), rest(.8), ...back()]; },
    // He starts at one end of the hem and rolls it flat all along, like dough.
    () => { const g = edge(), side = grab.side, s = side === 'right' ? -1 : (g[0] > 0 ? 1 : -1), a = side === 'right' ? [6.2, -5.7] : [-5.7 * s, -6.2], b = side === 'right' ? [6.2, 5.7] : [5.7 * s, -6.2]; let off = false;
      return [pause(.07, () => ball.face('wow')), jump(() => [...a, foot(...a)], 2.4, .4, { end: () => { cloth.puff(...a, .06); ball.squash(6); ball.face('push'); } }), { ...roll(() => b, .9), do(k, f, dt) { roll(() => b, 1).do(k, f, dt); if (!off && Math.hypot(pip.x - g[0], pip.y - g[1]) < 2.3) { off = true; drop(); swing += 4; } } }, { ...rest(1), start: () => { flatLook(); ball.squash(5); } }, ...back()]; },
    // You think he has gone. He is already in there, and he has all day. He stands clear of the label.
    () => {
      const [gx, gy] = edge(), side = grab.side, right0 = side === 'right', p = cloth.lay, clear = (tag.half + r + 14) / v, stop = right0 ? [gx - .5, clamp(Math.max(gy, (clear - 4.85) / .5), -5, 5.4)] : [clamp(Math.min(gx, p[knot * 3] - clear / .866), -5.2, 5), gy + .5], floor = -.12, behind = clamp(gx, -3, 3), g = grab;
      const near = right0 ? Math.round((stop[1] + HALF) / cloth.gap) * n + n - 1 : Math.round((stop[0] + HALF) / cloth.gap), own = Math.hypot(stop[0] - gx, stop[1] - gy) > 2.2;
      const come = jump(() => [...stop, floor], 0, .46, { end: () => { flatLook(); ball.squash(5); } }), go = come.do;
      return [jump(() => [behind, 7.7, floor], 1.5, .38, { end: () => { pip.under = true; stand(); } }), { ...come, do(k, a, dt) { if (own && k > .45 && !prop) raise(near, ...(right0 ? [stop[0] - .2, stop[1]] : [stop[0], stop[1] + .2])); lifting((k - .45) / .55); go(k, a, dt); if (grab === g && !own) g.most = 4.4; } },
        { long: 1.2, short: .5 }, { long: .4, short: .25, start: () => { drop(); lower(); swing += 3; } }, jump(() => [behind, 7.7, floor], 0, .5, { end: () => { pip.under = false; stand(); } }), ...back()]; },
  ];
  let later = -1;
  function stopThem() {
    let k = tries < ways.length ? tries : (later + 1 + Math.floor(Math.random() * 2)) % ways.length; tries++;
    if (k && grab.side === 'middle') k = 0; later = k; play(ways[k]()); say('Pip put it back.'); }
  /// Whether he has time for the next one: nothing going on, or only standing about.
  const freeNow = () => !act || !!act.steps[0]?.spare && act.t > .22;

  // MARK: Your hand

  let grab = null, lastGrab = { x: 0, y: -6, side: 'front' }, hand = null, swing = 0, angle = 0;
  /// Takes the sheet at one of its points. `sx, sy` is where the hand is, and without one it lifts by itself.
  function take(i, x, y) {
    const k = i * 3, p = cloth.p; grab = { i, x: p[k], y: p[k + 1], z: p[k + 2], hx: x, hy: y, dx: 0, dy: 0, up: 0, t: 0, side: i % n === n - 1 && i >= n ? 'right' : i < n ? 'front' : 'middle', auto: x === undefined }; lastGrab = grab;
    grab.pins = cloth.hold(i, .8); cloth.stir(); pull(0); wake(clockwork);
  }
  function pull(dt) {
    const g = grab; if (!g) return; g.t += dt; let up, side;
    if (g.auto) { up = 2.5 * smooth(g.t / .55); side = 0; } else { up = Math.max(0, -g.dy / v); side = g.dx / v; }
    const most = here ? 3.7 : .5; up = g.most ?? most * (1 - Math.exp(-up / most * 1.15)); side = clamp(side, -2.6, 2.6); g.up += (up - g.up) * Math.min(1, dt * 22);
    const lean = .3 * g.up, out = g.auto ? 0 : clamp(g.dy / v, 0, 1) * .5, bx = g.side === 'right' ? -lean + out : 0, by = g.side === 'right' ? 0 : lean - out;
    for (const o of g.pins) { o.x = g.x + o.dx + side * .75 * .866 + bx; o.y = g.y + o.dy + side * .75 * .5 + by; o.z = Math.max(g.z + o.dz + g.up, land.at(o.x, o.y) + .07); }
    if (here && freeNow() && (g.up > .95 || g.t > .45 && g.up > .4)) { act = null; stopThem(); }
  }
  function drop() { if (!grab) return; cloth.letGo(grab.pins); grab = null; grip.classList.remove('held'); tag.classList.remove('held'); }
  const near = (x, y) => { let best = -1, most = 1e9; const p = cloth.p; for (let i = 0; i < n * n; i++) { const [a, b] = screen(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]), rim = i < n || i % n === n - 1, d = Math.hypot(a - x, b - y) - (rim ? v * 2.2 : 0) - (p[i * 3] * .4455 - p[i * 3 + 1] * .7716) * .02 * v; if (d < most) { most = d; best = i; } } return best; };
  let knot = Math.round(n * .79);                                  // the point of the hem the label is tied to: the one in the middle of the picture
  function measure() { if (!cloth.lay) return; const p = cloth.lay; let best = 1e9; for (let i = 3; i < n - 3; i++) { const d = Math.abs(right(p[i * 3], p[i * 3 + 1])); if (d < best) { best = d; knot = i; } } el.style.setProperty('--below', `${Math.round(down(p[knot * 3], p[knot * 3 + 1], p[knot * 3 + 2]) * v - 4.45 * v + 14 + tag.offsetHeight + 20)}px`); }
  let press = null;
  const where = e => { const b = box.getBoundingClientRect(); return [e.clientX - b.left, e.clientY - b.top]; };
  for (const part of [grip, tag]) {
    part.addEventListener('pointerdown', e => { if (e.button || !e.isPrimary || press) return; const [x, y] = where(e); press = { id: e.pointerId, x, y, part, far: false, touch: e.pointerType === 'touch' }; hand = [x, y]; if (e.pointerType === 'mouse') e.preventDefault(); });
    part.addEventListener('pointermove', e => {
      const [x, y] = where(e); if (e.pointerType !== 'touch' || press) hand = [x, y];
      if (!press || press.id !== e.pointerId) { if (e.pointerType !== 'touch' && !act) ball.look((x - (last?.[0] ?? sx)) / 330, (y - (last?.[1] ?? sy)) / 260); return; }
      if (!press.far) { if (Math.hypot(x - press.x, y - press.y) < 5) return; press.far = true; try { part.setPointerCapture(e.pointerId); } catch {}
        if (still.matches) return calmly(); if (!ready || !drawing.g || Math.hypot(press.x - (last?.[0] ?? sx), press.y - (last?.[1] ?? sy)) < r) return;
        drop(); take(part === tag ? knot : near(press.x, press.y), press.x, press.y); part.classList.add('held'); }
      if (grab && !grab.auto) { grab.dx = x - press.x; grab.dy = y - press.y - (press.touch ? Math.abs(grab.dx) * .7 : 0); wake(clockwork); }
    });
    const up = e => { if (!press || press.id !== e.pointerId) return; const p = press; press = null; if (p.far) return drop(); if (e.type !== 'pointerup') return;
      const [a, b] = last || [sx, sy], px = (p.x - a) / r, py = (p.y - b) / r; if (Math.hypot(px, py) < 1 && !pip.under) { ball.poke(px, py); return; } peek(part === tag ? knot : near(p.x, p.y)); };
    part.addEventListener('pointerup', up); part.addEventListener('pointercancel', up);
  }
  const spotsToTry = [.42, .2, .62]; let turnOf = 0, wanted = null;
  /// Without a hand: it lifts by itself at one spot. Nobody asks in vain: when he is busy he shows that he heard it, and it happens as soon as he can.
  function peek(i) {
    if (still.matches || !drawing.g) return calmly();
    if (ready && here && !grab && freeNow()) return lift(i);
    wanted = { i, until: performance.now() + 5000 }; wake(clockwork); swing += (swing < 0 ? -1 : 1) * 2.6;
    if (here) { ball.squash(6); if (!ball.rides) flatLook(pip.under ? null : [box.clientWidth / 2, box.clientHeight]); } else if (ready && !here) cloth.puff(0, -5, .07);
  }
  function lift(i) {
    wanted = null; act = null; ball.rides = false;
    while (i === undefined) { const k = Math.round(n * spotsToTry[turnOf++ % 3]); if (pip.y > -4 || Math.abs(k * cloth.gap - HALF - pip.x) > 2.4) i = k; }
    const row = i / n | 0, col = i % n; take(col > n * .86 && row > n * .1 ? row * n + n - 1 : col);
  }
  button.addEventListener('click', () => peek());

  /// With motion turned off: a little light, then the sheet is down again and he is there.
  let quiet = false;
  function calmly() {
    if (quiet) { wanted = {}; ball.face('doubt'); return; } if (!here || !ready) return; quiet = true; wanted = null; say('Pip put it back.');
    const swap = change => { const s = document.createElement('canvas'); s.width = sheet.width; s.height = sheet.height; s.className = 'sheet'; paint(); s.getContext('2d').drawImage(sheet, 0, 0); sheet.after(s); change(); moved = true; paint(); s.animate({ opacity: [1, 0] }, { duration: 260, fill: 'forwards' }).finished.then(() => s.remove(), () => s.remove()); };
    const run = steps => { for (let i = 0; i < steps; i++) cloth.step(); }, i = Math.round(n * .42);
    swap(() => { take(i); grab.up = 1.7; for (let j = 0; j < 45; j++) { grab.t = 0; for (const o of grab.pins) { o.x = grab.x + o.dx; o.y = grab.y + o.dy + .4; o.z = grab.z + o.dz + 1.7 * Math.min(1, j / 20); } cloth.step(); } });
    setTimeout(() => { const [x, y] = edge(); swap(() => { drop(); Object.assign(pip, { x, y, z: foot(x, y) }); tell(); stand(0); run(70); }); rider.animate({ opacity: [0, 1] }, { duration: 260 }); flatLook(); }, 950);
    setTimeout(() => { swap(() => { const [x, y, z] = home(); Object.assign(pip, { x, y, z }); tell(); stand(0); run(70); }); rider.animate({ opacity: [0, 1] }, { duration: 260 }); ball.face('happy'); ball.look(0, 0); quiet = false; if (wanted) calmly(); }, 2500);
  }

  // MARK: Every frame

  const tell = () => { cloth.ball = here ? { x: pip.x, y: pip.y, z: pip.z + pip.r, r: pip.r, under: pip.under } : null; };
  let moved = true;
  function paint() { if (!drawing.g) return drawing.plain(cloth.p, v), hang(); if (moved) drawing.shape(cloth.p); moved = false; drawing.paint({ ball: { x: pip.x, y: pip.y, z: pip.z + pip.r, r: pip.r, under: pip.under }, seen: here, lit: glow, open, gate, colors, spots }); hang(); }
  /// The label and the light go where the hem is.
  function hang() {
    const p = cloth.p, k = knot * 3, [x, y] = screen(p[k], p[k + 1], p[k + 2]); tag.style.transform = `translate(${(x - tag.half).toFixed(2)}px,${(y + 14).toFixed(2)}px) rotate(${angle.toFixed(4)}rad)`;
    let gap = 0, at = 0; for (let i = 0; i < n * 2 - 1; i++) { const j = i < n ? i : (i - n + 1) * n + n - 1, h = p[j * 3 + 2] - (cloth.lay || p)[j * 3 + 2]; if (h > gap) { gap = h; at = j * 3; } }
    const was = open; open = smooth(gap, .5, 2.4); if (open && !was) stands(p[at], p[at + 1]); shape.style.opacity = (smooth(open, .1, .8) * .4).toFixed(3); if (open) gate = [p[at], p[at + 1]]; const [a, b] = screen(p[at], p[at + 1], p[at + 2] * .45); leak.style.opacity = open.toFixed(3); if (open) leak.style.transform = `translate(${a.toFixed(1)}px,${b.toFixed(1)}px) scale(${(.45 + open * .75).toFixed(3)})`;
  }
  /// Something of next month stands in that light and throws its shadow on the cloth. More than its shadow you don't get.
  const [thing, broad = 1.9] = [coming.town?.mark || 'cottage'].flat(); let drawn = false;
  function stands(x, y) {
    if (!drawn) { drawn = true; const url = `url(${new URL(`../img/town/${thing}.webp`, import.meta.url).href}), linear-gradient(#000 46%, transparent 71%)`; shape.style.setProperty('--pic', url); shape.style.setProperty('--shape', css(blend(light(coming.night[0], .4), [.42, .34, .6], .5))); }
    const w = 8.4, [l, t] = screen(clamp(x * .4, -1.6, 1.6) + 1.5, clamp(y * .3, -1.4, 1.4), 1.9); shape.style.width = shape.style.height = `${w * v}px`; shape.style.left = `${l - w * v / 2}px`; shape.style.top = `${t - w * v / 2}px`;
  }
  let owed = 0, tagX = null, second = 0;
  const clockwork = {
    step(dt) {
      // At first a coarse sheet falls first, for speed, and the fine one takes over from it.
      if (!ready) { const t = performance.now(); do { if (time < 260) { rough.stir(); rough.step(); } else { if (time === 260) cloth.like(rough); cloth.stir(); cloth.step(); } time++; } while (time < 330 && performance.now() - t < (seen ? 10 : 4)); if (time >= 330) { ready = true; time = 0; changed = true; cloth.lay = cloth.p.slice(); measure(); hang(); el.classList.add('ready'); } else return; }
      time += dt; second -= dt; if (second < 0) { second = .2; count(); }
      if (still.matches) { if (changed) { changed = false; tell(); for (let i = 0; i < 60; i++) cloth.step(); moved = true; paint(); } if (!seen) return false; return; }
      if (wanted && performance.now() > wanted.until) wanted = null;
      if (wanted && here && !grab && freeNow()) lift(wanted.i);
      if (act) acting(wanted ? dt * 1.8 : dt);                    // he hurries when somebody asks again
      if (grab) { cloth.stir(); pull(dt); }
      tell();
      const awake = cloth.quiet < 25 || act || grab || changed;
      if (awake) { owed = Math.min(owed + dt * 60, 2); while (owed >= 1) { cloth.step(); owed--; } changed = false; moved = true; }
      const k = cloth.p[knot * 3]; if (tagX !== null) swing += (k - tagX) * -2.2; tagX = k; swing += (-angle * 46 - swing * 3.1) * dt; angle += swing * dt;
      if (seen && (drawing.g || awake)) { glow = .24 + .1 * Math.sin(time * 1.15); paint(); }
      return seen && !document.hidden || act || grab || wanted ? undefined : false;
    },
  };

  // MARK: Coming and going

  new IntersectionObserver(([e], o) => { if (e.isIntersecting) { o.disconnect(); wake(clockwork); } }, { rootMargin: '150% 0px' }).observe(box);
  new IntersectionObserver(([e]) => { seen = e.isIntersecting; if (seen) { changed = true; wake(clockwork); } }).observe(box);
  document.addEventListener('visibilitychange', () => { if (!document.hidden && seen) wake(clockwork); });
  page.seat(seat, ball, {
    high: .3, low: .74,
    arrive() { here = true; changed = true; cloth.stir(); if (!still.matches) cloth.puff(pip.x, pip.y, .05); wake(clockwork); },
    rest() {
      act = wanted = null; drop(); lower(); const [x, y, z] = home(); Object.assign(pip, { x, y, z, under: false }); last = null; stand();
      ball.act = null; ball.up = 0; ball.rides = false; ball.w = [0, 0, 0]; ball.M = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]; ball.face('happy'); ball.look(0, 0); here = false; changed = true; wake(clockwork);
    },
  });
  count(); tag.half = tag.offsetWidth / 2; new ResizeObserver(() => { tag.half = tag.offsetWidth / 2; measure(); changed = true; }).observe(tag); new ResizeObserver(fit).observe(box); fit();
}
