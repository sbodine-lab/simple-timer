"""Puts wearables on Pip and lays them out to look at.   python3 Art/sheet.py OUT.png [options] [id ...]
Writes OUT.png (big, with names) and OUT-48.png (48 px, as small as the app ever draws them).
  --skin pip,tone-sky,...   bodies to use, one after another (or "all": every pair of thing and body)
  --eyes happy,work,...     moods, the same way (or "all")
  --each                    every thing on every body and mood given, one row per thing
  --size 200                how big one Pip is
  --from DIR                look for pictures there first (drafts, any size)
Without ids: every wear-*.png there is. "scarf+beanie" puts several things on at once."""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ICONS = os.path.join(HERE, "icons")
SPOT = {}
def spots():
    "Where each thing goes, read from the catalog so there is one list."
    import re
    f = os.path.join(HERE, "..", "Sources", "Gifts.swift")
    for m in re.finditer(r'\b[pwy]\("(\w+)", "[^"]*", \.(\w+)|id: "(\w+)", title: "[^"]*", at: \d+, spot: \.(\w+)', open(f).read()):
        SPOT[m[1] or m[3]] = m[2] or m[4]
spots()
ORDER = ["neck", "face", "head", "side"]
SKINS = ["pip", "tone-sky", "tone-mint", "tone-lilac", "tone-night", "tone-butter", "gold"]
EYES = ["happy", "hello", "wow", "work", "rest", "wait", "doubt", "push"]
cache = {}; FIRST = [ICONS]
def there(n): return next((f for f in (os.path.join(d, n + ".png") for d in FIRST) if os.path.exists(f)), None)
def pic(n):
    if n not in cache:
        im = Image.open(there(n)).convert("RGBA")
        cache[n] = im if im.size == (640, 640) else im.resize((640, 640), Image.LANCZOS)
    return cache[n]
def pip(things, skin="pip", eyes="happy"):
    im = Image.new("RGBA", (640, 640)); ids = [t for t in things.split("+") if t and t != "none"]
    for t in ids:
        if SPOT.get(t) == "back": im.alpha_composite(pic("wear-" + t))
    im.alpha_composite(pic(skin + "-body")); im.alpha_composite(pic("eyes-" + eyes))
    for t in ids: # what holds a thing on his back: straps, a clasp
        if SPOT.get(t) == "back" and there("wear-" + t + "-front"): im.alpha_composite(pic("wear-" + t + "-front"))
    for s in ORDER:
        for t in ids:
            if SPOT.get(t, "head") == s: im.alpha_composite(pic("wear-" + t))
    return im
def font(n):
    for f in ("/System/Library/Fonts/SFNS.ttf", "/System/Library/Fonts/Helvetica.ttc"):
        try: return ImageFont.truetype(f, n)
        except OSError: pass
    return ImageFont.load_default()
def sheet(cells, cols, size, out, label=True):
    pad = max(6, size // 16); lab = 20 if label else 0; w = size + pad; h = size + pad + lab
    rows = (len(cells) + cols - 1) // cols
    im = Image.new("RGB", (cols * w + pad, rows * h + pad), (250, 247, 243)); d = ImageDraw.Draw(im); f = font(13)
    for i, (t, s, e) in enumerate(cells):
        x, y = pad + i % cols * w, pad + i // cols * h
        p = pip(t, s, e).resize((size, size), Image.LANCZOS); im.paste(p, (x, y), p)
        if label: d.text((x + size / 2, y + size + 2), t if len({c[1:] for c in cells}) < 2 else f"{t} {s.replace('tone-', '')} {e}", fill=(110, 95, 90), font=f, anchor="ma")
    im.save(out); print(out, im.size)
if __name__ == "__main__":
    a = sys.argv[1:]; opt = {"--skin": "pip", "--eyes": "happy", "--size": "200", "--cols": "7", "--from": ICONS}; each = "--each" in a; a = [x for x in a if x != "--each"]
    for k in list(opt):
        if k in a: i = a.index(k); opt[k] = a[i + 1]; del a[i:i + 2]
    FIRST[:] = [opt["--from"], ICONS]; out, ids = a[0], a[1:] or sorted(f[5:-4] for f in os.listdir(ICONS) if f.startswith("wear-") and not f.endswith("-front.png"))
    skins = SKINS if opt["--skin"] == "all" else opt["--skin"].split(","); eyes = EYES if opt["--eyes"] == "all" else opt["--eyes"].split(",")
    if each: cells = [(t, s, e) for t in ids for s in skins for e in eyes]; cols = len(skins) * len(eyes)
    else: cells = [(t, skins[i % len(skins)], eyes[i % len(eyes)]) for i, t in enumerate(ids)]; cols = min(int(opt["--cols"]), len(cells))
    sheet(cells, cols, int(opt["--size"]), out); sheet(cells, max(cols, 11) if not each else cols, 48, out[:-4] + "-48.png", False)
