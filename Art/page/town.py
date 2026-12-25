#!/usr/bin/env python3
"""Brings the town's pictures to the website: python3 Art/page/town.py [folder with the art] [all]. Needs Pillow, numpy and cwebp (brew install webp).

Each month's things are the ones named in docs/js/spoilers.js, under `town`. The island and its loose plots are clay (Art/page/town),
and get the month's colors here: the top of a plot is cut from the app's own ground, the clay around it takes the color of the pavement
and the shore. With `all` the buildings, trees and prizes are fetched again too, after the art was redrawn."""
import glob, os, re, subprocess, sys, tempfile
import numpy as np
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__)); root = os.path.join(here, '..', '..'); out = os.path.join(root, 'docs', 'img', 'town')
args = [a for a in sys.argv[1:] if a != 'all']
art = args[0] if args else os.path.join(root, '..', 'Pip the Timer Work', 'Art', 'town')
app = os.path.join(art, '..', '..', 'Sources', 'World.swift')
own = {'sugar': 'sweets', 'puddle': 'puddles', 'blossom': 'bloom', 'cloud': 'clouds'}          # what the app calls a world, where the page has another name

def flat(x, y, z=0): return .866 * x + .5 * y, .227 * x - .393 * y - .891 * z                    # the camera of make-town.py
def load(path): return Image.open(path).convert('RGBA')
def save(im, name, q=88):
    with tempfile.NamedTemporaryFile(suffix='.png') as t:
        im.save(t.name); subprocess.run(['cwebp', '-quiet', '-q', str(q), '-alpha_q', '90', '-m', '6', t.name, '-o', os.path.join(out, name + '.webp')], check=True)
def pixels(im): return np.asarray(im).astype(float)
def picture(a): return Image.fromarray(np.clip(a, 0, 255).round().astype('uint8'))
def tone(a, x, y, r=3): return np.median(a[int(y) - r:int(y) + r + 1, int(x) - r:int(x) + r + 1, :3].reshape(-1, 3), axis=0)
def repaint(a, was, now, k=1.0):
    "The same light on another color. `k` says how much of it, for each pixel."
    b = a.copy(); b[..., :3] = a[..., :3] * (1 - k) + np.minimum(255, a[..., :3] * (np.array(now) / np.array(was))) * k; return b

# ---- what the months need
lines = re.findall(r'^  (\w+): \{.*?\btown: (\{.*\}) \},?$', open(os.path.join(root, 'docs', 'js', 'spoilers.js')).read(), re.M)
for name in sorted({n for _, t in lines for n in re.findall(r"'([a-z0-9-]+)'", t)}):
    for dark in ('', '~n'):
        # Some only come in the snow, and are simply themselves here.
        f = next((p for p in (os.path.join(art, name + k + '.png') for k in ((dark, '~s' + dark[1:]))) if os.path.exists(p)), None)
        if not f: print('no picture:', name + dark); continue
        if name in ('oak', 'pine', 'litpine'): continue                                         # these are there already, sharper
        save(load(f), name + dark)

# ---- the island and its plots
U, G = 168, 150                                                                                  # pixels for one unit, in a plot and in the app's ground
T = {k: pixels(load(os.path.join(here, 'town', 'tile' + k + '.webp'))) for k in ('', '~n', '~s', '~sn')}
B = {k: pixels(load(os.path.join(here, 'town', 'base' + k + '.webp'))) for k in ('', '~n', '~s', '~sn')}
n, m = T[''].shape[0], B[''].shape[0]; K = m / 11.4
yy, xx = np.mgrid[0:n, 0:n]; sx, sy = (xx - n / 2) / U, (yy - n / 2) / U + .2 * .891
det = -.4538; gx, gy = (-.393 * sx - .5 * sy) / det, (.866 * sy - .227 * sx) / det                # where each pixel is on top of the plot
roof = np.clip((.90 - np.maximum(abs(gx), abs(gy))) / .05, 0, 1)
ratio = B[''][..., 0] / np.maximum(B[''][..., 2], 1); low = np.clip((ratio - 1.16) / .16, 0, 1)  # the lower slab is warmer than the upper one

def rim(k): x, y = flat(0, -3.46, -.2); return tone(B[k], m / 2 + x * K, m / 2 + y * K)
def side(k): x, y = flat(0, -3.77, -.85); return tone(B[k], m / 2 + x * K, m / 2 + y * K)
def foot(k): return side(k) / (tone(T[''], n / 2 - 40, n / 2 + 100) / tone(T[''], n / 2, n / 2 - 30)) # as bright as it would be on top
for k in ('', '~n', '~s', '~sn'):
    save(picture(B[k]), 'base' + k, 84)
    save(picture(T[k]), 'tile' + k)
shores = {a: (int(b, 16), int(c, 16)) for a, b, c in re.findall(r'case \.(\w+): \(0x(\w{6}), 0x(\w{6})\)', open(app).read())} if os.path.exists(app) else {}
rgb = lambda h: np.array([h >> 16, h >> 8 & 255, h & 255], float)
for world, text in lines:
    if 'ground: 1' not in text: continue
    name = own.get(world, world)
    for dark in ('', '~n'):
        f = next(p for p in (os.path.join(art, f'ground-{name}{k}.png') for k in (('~s' + dark[1:] if 'white: 1' in text else dark), dark)) if os.path.exists(p)); g = load(f)
        a = pixels(g); mid = a.shape[0] / 2; at = lambda x, y, z=0: (mid + flat(x, y)[0] * G, mid + (flat(x, y)[1] - (z - .82) * .891) * G)
        grass = np.median(np.array([tone(a, *at(-1.04 + dx, -1.04 + dy)) for dx in (-.5, 0, .5) for dy in (-.5, 0, .5)]), axis=0)
        paved = np.median(np.array([tone(a, *at(q, -2.17, -.05)) for q in (-1.6, -.8, 0, .8, 1.6)]), axis=0)
        for letter, (px, py) in (('', (-1.04, -1.04)), ('-b', (1.04, 1.04))):
            t = repaint(T[dark], tone(T[dark], n / 2, n / 2 - 30), grass)
            c = at(px, py); s = G / U * .98; x0, y0 = c[0] - (n / 2) * s, c[1] - (n / 2 - .2 * .891 * U) * s
            cut = pixels(g.transform((n, n), Image.AFFINE, (s, 0, x0, 0, s, y0), Image.BICUBIC))
            t[..., :3] = t[..., :3] * (1 - roof[..., None]) + cut[..., :3] * roof[..., None]; save(picture(t), f'tile-{world}{letter}{dark}')
        shore = rgb(shores[name][bool(dark)]) if name in shores else foot(dark)
        b = repaint(B[dark], rim(dark), paved, (1 - low)[..., None]); lit = side(dark) / foot(dark); b = repaint(b, side(dark) / lit, shore, low[..., None])
        save(picture(b), f'base-{world}{dark}', 84)

# ---- everything else, when the art is new
if 'all' in sys.argv:
    for f in sorted(glob.glob(os.path.join(out, '*.webp'))):
        name = os.path.basename(f)[:-5]; p = os.path.join(art, name + '.png')
        if os.path.exists(p) and not name.startswith(('tile', 'base', 'icon')): save(load(p), name)
print('The town is here.', sum(os.path.getsize(p) for p in glob.glob(out + '/*')) // 1024, 'KB')
