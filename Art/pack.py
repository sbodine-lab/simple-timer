"""Makes pictures from Blender smaller without changing how they look.   python3 Art/pack.py Art/icons/wear-cape.png ...
Clears the color hidden under fully see-through pixels, drops Blender's notes and packs tighter. The color profile stays."""
import io, os, sys
from PIL import Image
was = now = 0
for p in sys.argv[1:]:
    im = Image.open(p); im.load()
    if im.mode != "RGBA": continue
    out = Image.new("RGBA", im.size); out.paste(im, (0, 0), im.split()[3].point(lambda v: 255 if v else 0))
    b = io.BytesIO(); out.save(b, "PNG", optimize=True, icc_profile=im.info.get("icc_profile")); b = b.getvalue(); a = os.path.getsize(p); was += a
    if len(b) < a: open(p, "wb").write(b)
    now += min(a, len(b))
print(f"{len(sys.argv)-1} pictures, {was//1024} KB to {now//1024} KB")
