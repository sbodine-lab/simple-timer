#!/usr/bin/env python3
"""Cuts Pip's layers for the website: python3 Art/page/cut.py. Needs Pillow and cwebp (brew install webp).

Every picture in Art/icons is 640 px with the ball at the same place. Here each layer is cut to its own edge, and
docs/js/art.js gets a list of where it goes, counted from the middle of the ball in halves of its width (radii)."""
import glob, json, os, subprocess, tempfile
from PIL import Image

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
icons, out = os.path.join(root, 'Art', 'icons'), os.path.join(root, 'docs', 'img', 'pip')
X, Y, R = 320, 386, 222          # the ball
EYE = (62, 34, 128)              # each eye's cell: this far left and right of the middle, this far below it, this wide
SIZE = 444                       # how large the ball is on the page's pictures, at most
# Only what the page shows. The rest stays in the app, where it is found one by one.
FREE = 'coral rose butter mint forest sky lilac night cocoa'.split()                    # colours from the start, in the app's order
WEAR = 'flower party glasses bow scarf straw'.split() + 'earmuffs lollipop rainhat flowercrown aviator shades ranger helmet apple shroom conductor santa'.split() + 'hearts bunny witch'.split()
os.makedirs(out, exist_ok=True)
for old in glob.glob(os.path.join(out, 'wear-*.webp')) + glob.glob(os.path.join(out, 'body-*.webp')): os.remove(old)

def load(name): return Image.open(os.path.join(icons, name + '.png')).convert('RGBA')
def save(im, name, q=90):
    with tempfile.NamedTemporaryFile(suffix='.png') as t:
        im.save(t.name)
        subprocess.run(['cwebp', '-quiet', '-q', str(q), '-alpha_q', '95', '-m', '6', t.name, '-o', os.path.join(out, name + '.webp')], check=True)
def edge(im): return im.getchannel('A').point(lambda v: 255 if v > 4 else 0).getbbox()

art = {'moods': [], 'wear': {}, 'tones': []}
for name in FREE:
    save(load(('pip' if name == 'coral' else 'tone-' + name) + '-body').crop((X - R, Y - R, X + R, Y + R)), 'body-' + name)
    art['tones'].append(name)

# All the eyes in one picture: a column for each mood, the left eye above the right one.
moods = sorted(os.path.basename(f)[5:-4] for f in glob.glob(os.path.join(icons, 'eyes-*.png')))
dx, dy, w = EYE
sheet = Image.new('RGBA', (w * len(moods), w * 2))
for i, m in enumerate(moods):
    im = load('eyes-' + m)
    for row, side in enumerate((-1, 1)):
        cx = X + side * dx
        half = im.crop((X - R * 2, 0, X, 640)) if side < 0 else im.crop((X, 0, X + R * 2, 640))
        only = Image.new('RGBA', im.size); only.paste(half, (X - R * 2, 0) if side < 0 else (X, 0))
        sheet.paste(only.crop((cx - w // 2, Y + dy - w // 2, cx + w // 2, Y + dy + w // 2)), (i * w, row * w))
save(sheet, 'eyes', 92)
art['moods'] = moods
art['eye'] = [round(dx / R, 4), round(dy / R, 4), round(w / R, 4)]

for name in WEAR:
    im = load('wear-' + name); a, b, c, d = edge(im)
    save(im.crop((a, b, c, d)), 'wear-' + name)
    art['wear'][name] = [round(v, 4) for v in ((a - X) / R, (b - Y) / R, (c - a) / R, (d - b) / R)]

with open(os.path.join(root, 'docs', 'js', 'art.js'), 'w') as f:
    f.write('// Written by Art/page/cut.py: where each of Pip\'s layers goes, from the middle of the ball, in radii.\nexport default ' + json.dumps(art, indent=1) + ';\n')
print('Pip is cut.', sum(os.path.getsize(p) for p in glob.glob(out + '/*')) // 1024, 'KB')
