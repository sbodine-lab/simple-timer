"""Pip as other balls, and the outfits from work, worlds and holidays. Loaded by make-icons.py, which lends its helpers.
Everything is built around the middle of the ball, 0,0,0 with a radius of 1, and moved up to where Pip stands."""
import numpy as np, bmesh

# ---- numbers that look like nature, the same every time
def _hash(i, j, k, s=0):
    n = (i*73856093 ^ j*19349663 ^ k*83492791 ^ s*2654435761) & 0xffffffff
    n = ((n ^ (n >> 13))*1274126177) & 0xffffffff; n = ((n ^ (n >> 15))*2246822519) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffffff)/float(0x1000000)
def noise(p, s=0):
    i = np.floor(p).astype(np.int64); f = p-i; f = f*f*f*(f*(f*6-15)+10); out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[..., 0] if a else 1-f[..., 0])*(f[..., 1] if b else 1-f[..., 1])*(f[..., 2] if c else 1-f[..., 2])
                out = out + w*_hash(i[..., 0]+a, i[..., 1]+b, i[..., 2]+c, s)
    return out
def fbm(p, n=4, s=0): return sum(noise(p*2**k+k*7.3, s+k)*.5**k for k in range(n))/sum(.5**k for k in range(n))
def cells(p, s=0):
    "How far to the nearest of many scattered points, and a number of its own for that point."
    i = np.floor(p).astype(np.int64); f = p-i; best = np.full(p.shape[:-1], 9.); who = np.zeros(p.shape[:-1])
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                x, y, z = i[..., 0]+a, i[..., 1]+b, i[..., 2]+c
                d = np.sqrt((a+_hash(x, y, z, s)-f[..., 0])**2+(b+_hash(x, y, z, s+1)-f[..., 1])**2+(c+_hash(x, y, z, s+2)-f[..., 2])**2)
                m = d < best; best = np.where(m, d, best); who = np.where(m, _hash(x, y, z, s+3), who)
    return best, who
def step(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def mix(a, b, t): return a*(1-t[..., None])+b*t[..., None]
def rgb(*c): return np.array(lin(c), dtype=float)
def unit(*v): v = np.array(v, float); return v/np.linalg.norm(v)
def turn(p, x=0, y=0, z=0):
    "The same points, seen by a ball that has been turned (degrees)."
    for a, (i, j) in ((x, (1, 2)), (y, (2, 0)), (z, (0, 1))):
        a = math.radians(a); q = p.copy(); q[..., i] = math.cos(a)*p[..., i]-math.sin(a)*p[..., j]; q[..., j] = math.sin(a)*p[..., i]+math.cos(a)*p[..., j]; p = q
    return p

# ---- skins: every point the camera sees is painted in numbers, then lit like Pip himself
E6 = math.radians(6); RIGHT = np.array([1, 0, 0.]); UP = np.array([0, math.sin(E6), math.cos(E6)]); TO = np.array([0, -math.cos(E6), math.sin(E6)])
SPAN = 1.01
def seen(n=1400):
    t = np.linspace(-SPAN, SPAN, n); u, v = np.meshgrid(t, t); k = np.minimum(1, .9999/np.maximum(1e-6, np.sqrt(u*u+v*v))); u = u*k; v = v*k
    return u[..., None]*RIGHT+v[..., None]*UP+np.sqrt(np.maximum(0, 1-u*u-v*v))[..., None]*TO
def melt(p, stops):
    "The same gradient as every tone: light at the top, deep at the bottom."
    a, b, c = (rgb(*s) for s in stops); x = np.clip(p@np.array([-.2, 0, .46])+.5, 0, 1)*2; first = x < 1; t = np.where(first, x, x-1)[..., None]
    w = (-t**3/6+t*t/2-t/2+1/6, t**3/2-t*t+2/3, -t**3/2+t*t/2+t/2+1/6, t**3/6)
    return np.where(first[..., None], w[0]*a+w[1]*a+w[2]*b+w[3]*c, w[0]*a+w[1]*b+w[2]*c+w[3]*c)
def near_eyes(p, w=.50, h=.33):
    "1 where the eyes sit, softly 0 around them."
    return 1-step(.75, 1.45, np.sqrt((p[..., 0]/w)**2+((p[..., 2]+.02)/h)**2))
def picture(a, name):
    n = a.shape[0]; out = np.ones((n, n, 4), np.float32); out[..., :3] = a if a.ndim == 3 else a[..., None]
    i = bpy.data.images.new(name, n, n, float_buffer=True, is_data=True); i.pixels.foreach_set(out.ravel()); i.update(); return i
def skin(color, height=None, depth=.03, rough=.5, coat=.18, coat_rough=.35, glow=.16, light=None, metal=0, normal=None, sheen=0, spec=.3):
    o = dot(); m = bpy.data.materials.new("skin"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; o.data.materials.clear(); o.data.materials.append(m)
    g = t.nodes.new("ShaderNodeNewGeometry"); xy = t.nodes.new("ShaderNodeCombineXYZ")
    for k, axis in enumerate((RIGHT, UP)):
        d = t.nodes.new("ShaderNodeVectorMath"); d.operation = "DOT_PRODUCT"; d.inputs[1].default_value = axis; t.links.new(g.outputs["Position"], d.inputs[0])
        a = t.nodes.new("ShaderNodeMath"); a.operation = "MULTIPLY_ADD"; a.inputs[1].default_value = .5/SPAN; a.inputs[2].default_value = .5-PZ*axis[2]*.5/SPAN
        t.links.new(d.outputs["Value"], a.inputs[0]); t.links.new(a.outputs[0], xy.inputs[k])
    def img(a, name):
        q = t.nodes.new("ShaderNodeTexImage"); q.image = picture(np.asarray(a, np.float32), name); q.interpolation = "Cubic"; q.extension = "EXTEND"; t.links.new(xy.outputs[0], q.inputs["Vector"]); return q.outputs["Color"]
    c = img(color, "color"); t.links.new(c, b.inputs["Base Color"]); t.links.new(c if light is None else img(light, "light"), b.inputs["Emission Color"])
    for k, v in (("Emission Strength", glow), ("Coat Weight", coat), ("Coat Roughness", coat_rough), ("Metallic", metal), ("Specular IOR Level", spec), ("Sheen Weight", sheen)): b.inputs[k].default_value = v
    if np.ndim(rough): t.links.new(img(rough, "rough"), b.inputs["Roughness"])
    else: b.inputs["Roughness"].default_value = rough
    if height is not None:
        n = t.nodes.new("ShaderNodeBump"); n.inputs["Strength"].default_value = 1; n.inputs["Distance"].default_value = depth
        t.links.new(img(height, "height"), n.inputs["Height"]); t.links.new(n.outputs[0], b.inputs["Normal"])
    if normal is not None:
        n = t.nodes.new("ShaderNodeNormalMap"); n.space = "WORLD"; t.links.new(img(normal*.5+.5, "normal"), n.inputs["Color"]); t.links.new(n.outputs[0], b.inputs["Normal"])
    return o
def to_line(p, pts):
    "How far to the nearest of these points on the ball."
    q = p.reshape(-1, 3).astype(np.float32); pts = np.asarray(pts, np.float32).T; best = np.concatenate([(q[i:i+100000]@pts).max(1) for i in range(0, len(q), 100000)])
    return np.arccos(np.clip(best, -1, 1)).reshape(p.shape[:-1])
def blur(a, s):
    f = np.fft.rfft2(a); y = np.fft.fftfreq(a.shape[0])[:, None]; x = np.fft.rfftfreq(a.shape[1])[None]; return np.fft.irfft2(f*np.exp(-2*(math.pi*s)**2*(x*x+y*y)), a.shape)

def orange():
    "Peel with fine pores, and the little green star where it hung."
    p = seen(); c = melt(p, ((.84, .27, .01), (.98, .46, .03), (1, .68, .18)))
    d, who = cells(p*19); pore = (1-step(.10, .46, d))*(.45+.55*who); low = fbm(p*2.6, 3, 5)
    c = c*(1-.20*pore)[..., None]*(.93+.14*low)[..., None]
    top = unit(.10, -.47, .88); a = np.arccos(np.clip(p@top, -1, 1)); e1 = np.cross(top, unit(0, 0, 1)); e1 /= np.linalg.norm(e1); e2 = np.cross(top, e1); th = np.arctan2(p@e2, p@e1)
    star = 1-step(-.012, .012, a-(.108+.046*np.cos(5*th+.4))); nub = 1-step(.022, .040, a); dimple = 1-step(.05, .30, a)
    c = mix(c, c*np.array([.80, .84, .7]), dimple*.8); c = mix(c, rgb(.36, .58, .22), star); c = mix(c, rgb(.62, .46, .24), nub)
    h = -.42*pore*(1-star)+1.0*low-1.5*dimple+1.0*star+.8*nub
    skin(c, h, .030, rough=.44, coat=.35, coat_rough=.28)
def tennis():
    "Felt, and the one long seam that runs all the way round."
    p = seen(); q = turn(turn(p, y=-9), x=90); q = turn(q, z=45); t = np.linspace(0, 2*math.pi, 1800); a, b = .82, .18
    seam = np.stack([a*np.cos(t)+b*np.cos(3*t), a*np.sin(t)-b*np.sin(3*t), 2*math.sqrt(a*b)*np.sin(2*t)], 1); d = to_line(q, seam)
    c = melt(p, ((.36, .52, .02), (.58, .72, .04), (.82, .91, .26)))
    fuzz = .6*fbm(p*62, 3, 2)+.4*fbm(p*24, 2, 5); lump = fbm(p*5, 3, 8); c = c*(.72+.56*fuzz)[..., None]*(1-.20*near_eyes(p))[..., None]
    line = 1-step(.030, .040, d); lip = np.exp(-((d-.052)/.016)**2)
    c = mix(c, rgb(.95, .96, .88), line); c = c*(1-.20*np.exp(-((d-.043)/.008)**2))[..., None]
    skin(c, .55*fuzz*(1-line)+.35*lump+.8*lip-.7*line, .030, rough=.85, coat=0, sheen=.35, glow=.17)
def beach():
    "Bright panels with white between, and the blue one in front so his eyes have a quiet place."
    p = seen(); pole = unit(-.10, -.34, .93); e1 = np.cross(pole, unit(0, -1, 0)); e1 /= np.linalg.norm(e1); e2 = np.cross(e1, pole); a = np.arctan2(p@e1, -(p@e2)); 
    f = unit(0, -1, -.05); a0 = math.atan2(f@e1, -(f@e2)); at = np.cumsum([0, 1.26, .28, 1.05, .28, 1.803, .28, 1.05]); at = np.append(at, 2*math.pi); b = np.mod(a-a0+.63, 2*math.pi); i = np.clip(np.searchsorted(at, b, side='right')-1, 0, 7); lat = np.arccos(np.clip(p@pole, -1, 1))
    white = rgb(.98, .96, .92); cols = np.stack([rgb(.10, .42, .90), white, rgb(.95, .20, .26), white, rgb(.16, .70, .46), white, rgb(1, .72, .10), white]); c = cols[i]
    tone = np.clip(p@np.array([-.2, 0, .46])+.5, 0, 1); c = c*(.80+.34*tone)[..., None]
    edge = np.minimum(b-at[i], at[i+1]-b)*np.sin(lat); cap = 1-step(.165, .172, lat); c = mix(c, rgb(.98, .96, .92)*1.0, cap)
    weld = np.exp(-(edge/.012)**2)*(1-cap); ringed = np.exp(-((lat-.168)/.012)**2); c = c*(1-.16*np.maximum(weld, ringed))[..., None]
    puff = step(0, .30, edge)*(1-cap)
    skin(c, .22*puff-.30*weld-.25*ringed+.25*cap, .040, rough=.30, coat=.6, coat_rough=.24, glow=.14, spec=.5)
def basket():
    "Pebbled leather and the real channels: two great circles and the two curves beside them."
    p = seen(); q = turn(turn(p, y=-10), x=24); x, y, z = q[..., 0], q[..., 1], q[..., 2]
    phi = np.arctan2(z, -y); f = .63-.13*np.cos(2*phi); side = np.abs(np.abs(x)-f)/np.sqrt(np.maximum(.2, 1-x*x))
    d = np.minimum(np.minimum(np.arcsin(np.minimum(1, np.abs(x))), np.arcsin(np.minimum(1, np.abs(z)))), side)
    c = melt(p, ((.55, .17, .03), (.80, .32, .07), (.96, .52, .20))); line = 1-step(.017, .025, d); groove = 1-step(.012, .055, d)
    w, who = cells(p*30, 4); peb = 1-step(.12, .60, w); c = c*(.86+.20*peb)[..., None]*(.94+.12*fbm(p*3, 3))[..., None]; c = mix(c, rgb(.13, .08, .07), line)
    skin(c, .34*peb*(1-groove)-1.5*groove, .030, rough=.55, coat=.12)
def yarn():
    "Wound this way and that: the strands on top cross the ones below."
    p = seen(); H = np.zeros(p.shape[:-1]); C_ = np.zeros(p.shape); base = melt(p, ((.44, .06, .27), (.70, .13, .40), (.90, .38, .56))); w = .058
    turns = [(1, .2, .3, .9), (.1, .3, 1, .9), (.6, -.1, .8, .55), (-.7, .2, .75, .50), (.9, .4, -.25, .44), (.12, -.30, .95, .33), (-.95, .1, .35, .22), (.55, .55, .75, .24)]
    for k, (ax, ay, az, width) in enumerate(turns):
        n = unit(ax, ay, az); e1 = np.cross(n, unit(.3, .9, .2)); e1 /= np.linalg.norm(e1); e2 = np.cross(n, e1); along = np.arctan2(p@e2, p@e1)
        s = np.arcsin(np.clip(p@n, -1, 1))+.020*np.sin(along*2+k)+.006*np.sin(along*5+2*k); r = s/w; i = np.round(r); f = (r-i)*2
        inside = np.abs(i) <= round(width/w); prof = np.sqrt(np.maximum(0, 1-f*f)); ply = .5+.5*np.sin(along*78+f*2.4+i*1.7); tint = .90+.20*_hash(i.astype(np.int64), np.full_like(i, k, np.int64), np.zeros_like(i, np.int64))
        h = k*.9+prof+.16*ply*prof; over = ((np.abs(s)-width)/w); shade = np.where(inside, 1, .55+.45*step(.4, 2.6, over)); C_ = C_*shade[..., None]
        put_ = inside & (prof > .05); H = np.where(put_, h, H); C_ = np.where(put_[..., None], base*((.38+.62*prof)*(.88+.16*ply)*tint)[..., None], C_)
    skin(C_, H, .026, rough=.80, coat=0, sheen=.30, glow=.17)
def melon():
    "Dark jagged stripes, two of them just where his eyes go."
    p = seen(); pole = unit(.14, -.30, .94); e1 = np.cross(pole, unit(0, -1, 0)); e1 /= np.linalg.norm(e1); e2 = np.cross(e1, pole); a = np.arctan2(p@e1, -(p@e2)); lat = np.arccos(np.clip(p@pole, -1, 1)); s = np.sin(lat)
    f = unit(0, -1, -.05); a0 = math.atan2(f@e1, -(f@e2)); jag = (fbm(p*5, 2, 3)-.5)*.75+(fbm(p*15, 3, 9)-.5)*.75; k = np.cos(10*(a-a0)+math.pi)+jag*1.6
    dark = step(-.22, .02, k)*step(.10, .26, lat+.12*(fbm(p*9, 2)-.5)); fine = step(.60, .68, fbm(p*np.array([22, 22, 7]), 3, 6))*(1-dark)
    light = melt(p, ((.30, .52, .12), (.50, .72, .24), (.74, .87, .46))); deep = melt(p, ((.02, .20, .10), (.05, .32, .15), (.16, .47, .24)))
    c = mix(light, deep, dark); c = mix(c, light*.72, fine*.6); nub = 1-step(.052, .066, lat); dimple = 1-step(.04, .24, lat); c = mix(c, c*.8, dimple*.7); c = mix(c, rgb(.50, .42, .20), nub)
    skin(c, .10*dark-1.4*dimple+1.6*nub+.5*fbm(p*3, 2), .028, rough=.34, coat=.5, coat_rough=.24)
def marble():
    "Blue glass with ribbons of color twisting deep inside. Each point follows its own ray through the glass."
    p = seen(1000); i = -TO; eta = 1/1.16; ci = -(p@i); r = eta*i+(eta*ci-np.sqrt(1-eta*eta*(1-ci*ci)))[..., None]*p; L = -2*np.sum(p*r, -1); N = 110
    A = unit(.62, .18, .76); e1 = unit(*np.cross(A, unit(0, 1, 0))); e2 = np.cross(A, e1); col = np.zeros(p.shape); T = np.ones(p.shape[:-1]); wob = (noise(p*2.1, 4)-.5)*.5
    glass = melt(p, ((.02, .16, .44), (.03, .13, .42), (.10, .36, .74))); calm = near_eyes(p, .50, .32)
    for k in range(N):
        q = p+r*(L*(k+.5)/N)[..., None]; h = q@A; x = q@e1; y = q@e2; rad = np.sqrt(x*x+y*y); a = np.arctan2(y, x)+3.0*h+wob; end = np.sqrt(np.maximum(0, 1-h*h)); far = (k+.5)/N*L/2
        for ph, cc, wd, lo, hi in ((0, (1, .46, .10), .070, .14, .82), (.50, (1, .93, .80), .034, .34, .88), (2.9, (.10, .88, .82), .070, .14, .82), (3.4, (.80, 1, 1), .034, .34, .88)):
            d = np.abs(np.mod(a-ph+math.pi, 2*math.pi)-math.pi)*np.maximum(rad, .05); al = np.clip((1-step(wd*.35, wd, d))*step(lo, lo+.10, rad/np.maximum(end, .05))*(1-step(hi-.08, hi, rad/np.maximum(end, .05)))*.34*L/2*(1-.80*calm), 0, 1)
            fog = np.exp(-1.15*far)[..., None]; sh = (.70+.45*np.clip(q@unit(-.4, -.4, .8), -.6, 1))[..., None]; col += (T*al)[..., None]*(rgb(*cc)*sh*fog+glass*(1-fog)); T = T*(1-al)
    glow = np.exp(-(((p@RIGHT)-.40)**2+((p@UP)+.66)**2)/.09); rim = step(.80, 1, 1-ci)
    c = col+T[..., None]*(glass+glow[..., None]*rgb(.18, .66, .98)*.7); c = c*(1-.40*near_eyes(p, .46, .30))[..., None]+rim[..., None]*rgb(.30, .66, 1)*.35
    skin(c, None, rough=.12, coat=1, coat_rough=.10, glow=.50, spec=.6)
def eight():
    "Black and glossy. The eight sits up on one side, out of the way of his eyes."
    p = seen(); c = melt(p, ((.025, .025, .045), (.06, .06, .10), (.17, .17, .26))); o = unit(.50, -.60, .60); up = unit(*(np.array([.10, 0, 1.])-(np.array([.10, 0, 1.])@o)*o)); rt = np.cross(up, o)*1.0
    x = p@rt; y = p@up; front = p@o > 0; a = np.arccos(np.clip(p@o, -1, 1)); disc = 1-step(.292, .302, a)
    top = np.hypot(x*1.06, y-.082); bot = np.hypot(x, y+.078); d = np.minimum(np.abs(top-.062)-.026, np.abs(bot-.080)-.029); num = (1-step(-.005, .005, d))*front
    c = mix(c, rgb(.97, .95, .92), disc); c = mix(c, rgb(.07, .07, .11), num)
    skin(c, None, rough=.24, coat=1, coat_rough=.15, glow=.12, spec=.5)
LAND = [[(-166,62),(-162,70),(-150,71),(-128,70),(-110,70),(-95,71),(-86,68),(-80,64),(-93,60),(-85,55),(-80,51),(-77,60),(-70,61),(-62,57),(-54,52),(-62,46),(-70,43),(-74,38),(-80,32),(-80,25),(-84,29),(-90,30),(-97,27),(-97,20),(-91,18),(-87,21),(-86,15),(-83,13),(-82,9),(-77,7),(-85,8),(-95,14),(-106,20),(-114,30),(-124,41),(-125,49),(-135,58),(-150,60)],
    [(-54,60),(-43,60),(-22,70),(-18,80),(-40,83),(-62,81),(-68,77),(-54,70)], [(-78,8),(-72,12),(-62,10),(-52,4),(-49,0),(-37,-5),(-36,-10),(-40,-20),(-48,-27),(-54,-35),(-60,-39),(-66,-45),(-68,-55),(-75,-52),(-73,-38),(-71,-28),(-71,-18),(-77,-12),(-82,-5),(-79,2)],
    [(-17,21),(-17,14),(-12,7),(-7,4),(3,6),(9,4),(9,-2),(13,-10),(12,-18),(17,-30),(20,-35),(28,-33),(33,-26),(36,-19),(40,-14),(40,-3),(51,12),(43,11),(37,20),(33,30),(20,32),(11,35),(10,37),(-6,36),(-11,29)],
    [(-9,36),(-10,43),(-2,44),(-3,48),(4,52),(9,55),(6,59),(6,63),(15,69),(27,71),(42,67),(62,69),(76,73),(105,77),(140,73),(170,69),(180,65),(160,58),(142,54),(131,42),(122,38),(121,30),(108,20),(105,9),(98,8),(91,22),(80,14),(77,7),(72,20),(60,25),(56,24),(58,19),(45,12),(38,24),(36,36),(27,37),(22,37),(18,41),(12,40),(8,44),(2,42),(-2,37)],
    [(-7,50),(2,51),(0,55),(-4,59),(-7,56)], [(-24,64),(-14,64),(-14,67),(-23,67)], [(114,-22),(130,-12),(142,-11),(153,-26),(149,-38),(138,-34),(116,-35)], [(44,-25),(48,-14),(50,-16),(47,-26)]]
def earth():
    "The Atlantic in front of him, clay land on both sides, and a few clouds that stand off the ground."
    p = seen(); q = turn(turn(p, y=8), x=-21); lat = np.degrees(np.arcsin(np.clip(q[..., 2], -1, 1))); lon = np.degrees(np.arctan2(q[..., 0], -q[..., 1]))-41; lon = np.mod(lon+180, 360)-180
    m = np.zeros(lat.shape)
    for poly in LAND:
        ins = np.zeros(lat.shape, bool)
        for (x0, y0), (x1, y1) in zip(poly, poly[1:]+poly[:1]):
            if y0 != y1: ins ^= ((y0 > lat) != (y1 > lat)) & (lon < (x1-x0)*(lat-y0)/(y1-y0)+x0)
        m = np.maximum(m, ins)
    m = np.maximum(m, (lat < -70)*1.); s = blur(m, 14); land = step(.44, .56, s); lift = step(.38, .86, s); shore = step(.10, .5, blur(m, 34))
    sea = mix(melt(p, ((.03, .20, .55), (.07, .38, .80), (.28, .64, .96))), rgb(.22, .66, .90), shore*.45)
    green = melt(p, ((.16, .44, .20), (.34, .64, .26), (.60, .80, .40))); dry = step(.52, .66, fbm(q*3.2, 3, 4)+.24*np.exp(-((lat-22)/10)**2)*(lon > -20)-.05); ground = mix(green, melt(p, ((.70, .50, .24), (.88, .70, .38), (.96, .82, .54))), dry); ice = step(61, 69, np.abs(lat)+8*(fbm(q*6, 2)-.5)); ground = mix(ground, rgb(.96, .97, .98), ice)
    c = mix(sea, ground, land)
    skin(c, lift+.10*fbm(q*7, 3)*land, .055, rough=.46, coat=.22, coat_rough=.3)
    for x, z, k in ((.06, .44, 1.0), (-.50, -.50, 1.05), (.62, -.16, .85), (-.70, .30, .75)): cloud(x, z, k)
def cloud(x, z, k):
    y = -math.sqrt(1-x*x-z*z); n = Vector((x, y, z)); o = Vector((1, 0, 0)); o = (o-o.dot(n)*n).normalized(); parts = []
    for a, r, b in ((-.150, .072, 0), (-.045, .112, .034), (.075, .094, .016), (.175, .062, -.002)):
        c = (n+o*a*k+n.cross(o)*-b*k).normalized()*1.012; q = ball(r*k, c.x, c.y, c.z+PZ, "snow"); q.rotation_mode = "QUATERNION"; q.rotation_quaternion = n.to_track_quat("Z", "Y"); q.scale = (1, 1, .55)
def gold(eyes_=None):
    "Real gold: it mirrors a bright room above, a dark line at the horizon and a warm floor."
    p = seen(); r = 2*(p@TO)[..., None]*p-TO; h = r@unit(-.22, 0, 1)+.07*np.sin(3*r[..., 0]); keys = ((-1, (.76, .50, .10)), (-.66, (.80, .54, .12)), (-.34, (.80, .54, .12)), (-.02, (.87, .61, .14)), (.30, (.97, .76, .28)), (.56, (1, .93, .66)), (.80, (.98, .78, .32)), (1, (1, .88, .54)))
    c = np.stack([np.interp(h, [k for k, _ in keys], [lin(v)[j] for _, v in keys]) for j in range(3)], -1); c = c*(1-.10*near_eyes(p))[..., None]
    skin(c, None, rough=.30, coat=.8, coat_rough=.14, glow=.30, metal=.35, spec=.5)
    if eyes_: eyes(MOODS[eyes_])
def disco():
    "Rows of little mirrors. Each one looks a slightly different way, so some of them catch the light."
    p = seen(); pole = unit(.12, -.26, .95); e1 = unit(*np.cross(pole, unit(0, -1, 0))); e2 = np.cross(e1, pole); th = np.arccos(np.clip(p@pole, -1, 1)); a = np.arctan2(p@e1, -(p@e2)); rows = 17; g = math.pi/rows
    i = np.clip(np.floor(th/g), 0, rows-1).astype(np.int64); tm = (i+.5)*g; cnt = np.maximum(3, np.round(2*math.pi*np.sin(tm)/g)); k = np.floor((a+math.pi)/(2*math.pi)*cnt).astype(np.int64); am = (k+.5)/cnt*2*math.pi-math.pi
    dy = np.abs(th-tm)/g; dx = np.abs(a-am)*np.sin(th)/g*(2*math.pi*np.sin(tm)/g/cnt); e = np.maximum(dx, dy); face = 1-step(.42, .455, e)
    N_ = np.sin(tm)[..., None]*(np.sin(am)[..., None]*e1-np.cos(am)[..., None]*e2)+np.cos(tm)[..., None]*pole; z0 = np.zeros_like(i)
    r1, r2, r3, r4 = (_hash(i, k, z0, s) for s in (11, 12, 13, 14)); N_ = N_+.11*(np.stack([r1, r2, r3], -1)-.5)*2; N_ /= np.linalg.norm(N_, axis=-1, keepdims=True)
    cols = np.stack([rgb(.62, .66, .84), rgb(.74, .78, .92), rgb(.56, .60, .82), rgb(.80, .72, .92), rgb(.60, .78, .92)]); c = cols[(r4*5).astype(int) % 5]*(.55+.75*r1)[..., None]*(.72+.5*np.clip(p@np.array([-.3, 0, .6])+.5, 0, 1))[..., None]
    calm = near_eyes(p, .60, .40); c = c*(1-.74*calm)[..., None]; lit = step(.80, 1, r2)*(1-calm); c = mix(c, rgb(1, .97, .94), lit*.75); c = mix(rgb(.10, .10, .20)*np.ones_like(c), c, face)
    skin(c, None, rough=.14, coat=0, metal=.55, normal=N_, glow=.34, spec=.5)
    for x, z, k in ((-.50, .52, 1.35), (.66, .30, .95), (-.62, -.42, .75)): glint(x, z, k)
def glint(x, z, k):
    "A small four-pointed sparkle."
    m = bpy.data.materials.get("glint") or bpy.data.materials.new("glint"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Emission Color"].default_value = (1, 1, 1, 1); b.inputs["Emission Strength"].default_value = 1
    y = -math.sqrt(1-x*x-z*z)-.14; pts = []
    for i in range(48): a = i*2*math.pi/48; r = k*.15*(.16+.84*abs(math.cos(2*a))**4.5)*(1 if i % 24 > 5 and i % 24 < 19 else 1.2); pts.append((x+r*math.sin(a), y, z+PZ+r*math.cos(a)))
    me = bpy.data.meshes.new("k"); me.from_pydata([(x, y-.01, z+PZ)]+pts, [], [(0, 1+i, 1+(i+1) % 48) for i in range(48)]); me.materials.append(m); bpy.context.collection.objects.link(bpy.data.objects.new("k", me))
def galaxy():
    "A bright swirl up on one side, its arms going all the way round him, and stars."
    p = seen(); o = unit(-.46, -.66, .60); e1 = unit(*np.cross(o, unit(-.25, 0, 1))); e2 = np.cross(e1, o); r = np.arccos(np.clip(p@o, -1, 1)); x = p@e1; y = (p@e2)/.62; rr = np.where(p@o > 0, np.hypot(x, y), r+.2); a = np.arctan2(y, x)
    warp = (fbm(p*4, 4, 2)-.5); arm = (.5+.5*np.cos(2*a+6.2*np.log(rr+.10)+warp*2.6))**2.2; fade = np.exp(-rr*1.25)*step(.02, .16, rr); dust = fbm(p*9, 4, 6); neb = step(.35, .8, fbm(p*2.2, 4, 12)); calm = near_eyes(p, .50, .32)
    c = melt(p, ((.03, .02, .12), (.08, .05, .26), (.20, .11, .44))); light = arm*fade*(.55+.9*dust)*(1-.72*calm)
    hue = step(.10, .95, rr); c = c+(light*1.5)[..., None]*(rgb(1, .52, .80)*(1-hue[..., None])+rgb(.40, .50, 1)*hue[..., None]); c = c+(neb*.10*(1-.6*calm))[..., None]*rgb(.75, .35, .95)
    core = np.exp(-(rr/.10)**2)+.45*np.exp(-(rr/.26)**2); c = c+core[..., None]*rgb(1, .86, .72)
    for f, s, sz, st in ((13, 3, .11, .9), (7, 9, .085, 1.6)):
        d, who = cells(p*f, s); star = np.exp(-(d/(sz*(.5+.9*who)))**2)*(who > (.35 if f > 10 else .62)); tw = np.where((who*7 % 1 > .5)[..., None], rgb(1, .95, .86), rgb(.80, .88, 1)); c = c+(star*st*(1-calm))[..., None]*tw
    skin(np.clip(c, 0, 1.2), None, rough=.34, coat=.6, coat_rough=.22, glow=.55, spec=.4)

THINGS = {f"ball-{n}-body": f for n, f in dict(orange=orange, tennis=tennis, beach=beach, basket=basket, yarn=yarn, melon=melon, marble=marble, eight=eight, earth=earth, disco=disco, galaxy=galaxy).items()}
THINGS.update({"gold-body": gold, **{f"gold-{m}": (lambda m=m: gold(m)) for m in MOODS}})

# ---- shapes for clothes
C.update(linen=(.955,.94,.915), violet=(.50,.30,.80), white2=(.99,.97,.94), fleece=(1,.985,.96), wine=(.60,.07,.20), cherry=(.86,.07,.13), brick=(.74,.14,.16), brickd=(.42,.06,.11), royal=(.13,.33,.86), royald=(.09,.22,.62), denim=(.25,.42,.72), marine=(.11,.17,.36), teal=(.03,.47,.50), teald=(.02,.32,.36),
    char=(.15,.15,.20), choc=(.36,.19,.12), tan=(.80,.52,.28), leather=(.62,.33,.16), khaki=(.70,.56,.34), fur=(.985,.93,.83), fresh=(.42,.76,.28), freshd=(.24,.56,.22), hard=(1,.65,.05), rain=(.98,.71,.07), silver=(.80,.82,.87), berry=(.80,.10,.40), peach=(1,.72,.58), petal=(1,.60,.72), lilacs=(.72,.58,.95), indigo=(.30,.27,.62), brass=(.95,.67,.22), pencil=(1,.74,.10), curl=(.875,.855,.82), rosy=(1,.62,.68))
def special(n, color, rough=.42, metal=0, coat=.25, alpha=1, glow=0):
    if n not in mats:
        m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
        for k, v in (("Base Color", (*lin(color), 1)), ("Roughness", rough), ("Metallic", metal), ("Coat Weight", coat), ("Coat Roughness", .1), ("Alpha", alpha), ("Emission Color", (*lin(color), 1)), ("Emission Strength", glow)): b.inputs[k].default_value = v
        mats[n] = m
    return n
def shiny(): return special("shinygold", (1, .70, .22), .28, .55, .4, 1, .10)
def steel(): return special("steel", (.84, .87, .92), .25, .5, .4, 1, .10)
def striped(n, a, b, way, every, part, start=0):
    "Color b as stripes on color a, across the direction given."
    if n not in mats:
        m = mat(a).copy(); mats[n] = m; t = m.node_tree; g = t.nodes.new("ShaderNodeTexCoord"); d = t.nodes.new("ShaderNodeVectorMath"); d.operation = "DOT_PRODUCT"; d.inputs[1].default_value = tuple(q/every for q in way)
        x = t.nodes.new("ShaderNodeMath"); x.operation = "ADD"; x.inputs[1].default_value = 50+start; y = t.nodes.new("ShaderNodeMath"); y.operation = "FRACT"; z = t.nodes.new("ShaderNodeMath"); z.operation = "LESS_THAN"; z.inputs[1].default_value = part; w = t.nodes.new("ShaderNodeMix"); w.data_type = "RGBA"
        w.inputs[6].default_value = (*lin(C[a]), 1); w.inputs[7].default_value = (*lin(C[b]), 1); t.links.new(g.outputs["Object"], d.inputs[0]); t.links.new(d.outputs["Value"], x.inputs[0]); t.links.new(x.outputs[0], y.inputs[0]); t.links.new(y.outputs[0], z.inputs[0]); t.links.new(z.outputs[0], w.inputs[0]); t.links.new(w.outputs[2], t.nodes["Principled BSDF"].inputs["Base Color"])
    return n
def see_through(n, color, face=.10, rim=.55, glow=.25):
    "Clear glass you look straight through, and that only shows towards its edge."
    if n not in mats:
        m = bpy.data.materials.new(n); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; out = t.nodes["Material Output"]; tr = t.nodes.new("ShaderNodeBsdfTransparent"); mx = t.nodes.new("ShaderNodeMixShader"); lw = t.nodes.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value = .5
        pw = t.nodes.new("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = 3; ma = t.nodes.new("ShaderNodeMath"); ma.operation = "MULTIPLY_ADD"; ma.inputs[1].default_value = rim; ma.inputs[2].default_value = face
        for k, v in (("Base Color", (*lin(color), 1)), ("Roughness", .08), ("Emission Color", (*lin(color), 1)), ("Emission Strength", glow), ("Coat Weight", 1), ("Coat Roughness", .03)): b.inputs[k].default_value = v
        t.links.new(lw.outputs["Facing"], pw.inputs[0]); t.links.new(pw.outputs[0], ma.inputs[0]); t.links.new(ma.outputs[0], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(b.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], out.inputs["Surface"]); mats[n] = m
    return n
def tint(n, color, alpha):
    "Colored glass: the same everywhere, so his eyes show through."
    return special(n, color, .12, 0, .6, alpha, .12)
def dress(o, cs):
    for c in ([cs] if isinstance(cs, str) else cs): o.data.materials.append(mat(c))
    for q in o.data.polygons: q.use_smooth = True
    return o
def grid(P, c, cu=False, cv=False, pick=None):
    "A sheet of points as a smooth skin. cu and cv close it in one direction or the other."
    nu, nv = P.shape[:2]; faces = []; which = []
    for i in range(nu if cu else nu-1):
        for j in range(nv if cv else nv-1):
            a, b, d, e = i*nv+j, i*nv+(j+1) % nv, ((i+1) % nu)*nv+j, ((i+1) % nu)*nv+(j+1) % nv; faces.append((a, b, e, d)); which.append(pick(i, j) if pick else 0)
    me = bpy.data.meshes.new("s"); me.from_pydata(P.reshape(-1, 3).tolist(), [], faces); me.update(); me.polygons.foreach_set("material_index", which)
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); bmesh.ops.dissolve_degenerate(b, edges=b.edges, dist=1e-6); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free()
    o = bpy.data.objects.new("s", me); bpy.context.collection.objects.link(o); return dress(o, c)
def soft(pts, k=3, closed=False):
    "Cut the corners off a line again and again until it is round."
    p = [np.array(q, float) for q in pts]
    for _ in range(k):
        q = [] if closed else [p[0]]
        for a, b in zip(p, p[1:]+(p[:1] if closed else [])): q += [a*.75+b*.25, a*.25+b*.75]
        p = q if closed else q[:1]+q[2:-1]+[p[-1]]
    return np.array(p)
def spin(profile, c, k=3, seg=128, pick=None, wave=None):
    "Turned like a pot on a wheel: (distance from the middle, height) from the inside of the brim up to the top."
    p = soft(profile, k) if k else np.array(profile, float); a = np.arange(seg)*2*math.pi/seg-math.pi/2; r = p[:, :1]*np.ones(seg); z = p[:, 1:]*np.ones(seg)
    if wave: r, z = wave(r, z, a[None]*np.ones_like(r))
    return grid(np.stack([r*np.cos(a), r*np.sin(a), z], -1), c, cv=True, pick=pick)
def smooth_line(pts, n, closed=False):
    p = np.array(pts, float); m = len(p); ts = np.linspace(0, m if closed else m-1, n, endpoint=not closed); out = []
    for t in ts:
        i = min(int(t), m-1 if closed else m-2); f = t-i; g = (lambda k: p[k % m]) if closed else (lambda k: p[k] if 0 <= k < m else (2*p[0]-p[1] if k < 0 else 2*p[-1]-p[-2]))
        a, b, d, e = g(i-1), g(i), g(i+1), g(i+2); out.append(.5*((2*b)+(-a+d)*f+(2*a-5*b+4*d-e)*f*f+(-a+3*b-3*d+e)*f**3))
    return np.array(out)
def sweep(pts, r, c, flat=(1, 1), n=90, seg=40, closed=False, pick=None, up=(0, -1, 0), caps=True):
    "A soft tube along a line. r is one number or one for each point; flat squeezes it sideways or across."
    pts = [tuple(p) for p in pts]; r = list(r) if isinstance(r, (list, tuple)) else [r]*len(pts); L = smooth_line([(*p, q) for p, q in zip(pts, r)], n, closed); P = L[:, :3]; R = np.maximum(L[:, 3], 1e-4)
    T = np.roll(P, -1, 0)-np.roll(P, 1, 0) if closed else np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); u = np.array(up, float); rings = []
    if closed: fr = [u-T[i]*(u@T[i]) for i in range(n)]
    else:
        fr = []; q = u
        for i in range(n): q = q-T[i]*(q@T[i]); q = q/np.linalg.norm(q); fr.append(q)
    a = np.arange(seg)*2*math.pi/seg
    def ring_(i, k=1, push=0):
        f = fr[i]/np.linalg.norm(fr[i]); s = np.cross(T[i], f); return P[i]+T[i]*push+R[i]*k*(np.cos(a)[:, None]*f*flat[1]+np.sin(a)[:, None]*s*flat[0])
    ids = []
    if caps and not closed:
        for k in np.linspace(0, math.pi/2, 9)[:-1]: rings.append(ring_(0, math.sin(k), -R[0]*min(flat)*math.cos(k))); ids.append(0)
    for i in range(n): rings.append(ring_(i)); ids.append(i)
    if caps and not closed:
        for k in np.linspace(0, math.pi/2, 9)[:-1][::-1]: rings.append(ring_(n-1, math.sin(k), R[-1]*min(flat)*math.cos(k))); ids.append(n-1)
    return grid(np.array(rings), c, cu=closed, cv=True, pick=(lambda i, j: pick(ids[i]/n, j/seg)) if pick else None)
def done(o):
    "Turn all its modifiers into plain points."
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.convert(target="MESH"); return bpy.context.object
def flatshape(outline, c, depth=.05, bevel=.02, holes=(), y=0, k=0, fine=.02):
    "A shape cut from a slab of clay, facing you, with round edges."
    cu = bpy.data.curves.new("f", "CURVE"); cu.dimensions = "2D"; cu.fill_mode = "BOTH"; cu.extrude = max(0, depth/2-bevel); cu.bevel_depth = bevel; cu.bevel_resolution = 5
    for line in (outline, *holes):
        line = soft(line, k, True) if k else np.array(line, float); s = cu.splines.new("POLY"); s.points.add(len(line)-1); s.use_cyclic_u = True
        for q, (x, z) in zip(s.points, line): q.co = (x, z, 0, 1)
    o = bpy.data.objects.new("f", cu); bpy.context.collection.objects.link(o); o = done(o); b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); b.to_mesh(o.data); b.free()
    if fine: m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = fine; m.use_smooth_shade = True; m = o.modifiers.new("s", "SMOOTH"); m.iterations = 4; o = done(o)
    for v in o.data.vertices: v.co = (v.co.x, y-v.co.z, v.co.y)
    b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(o.data); b.free(); o.data.materials.clear(); return dress(o, c)
def drape(o, R=1.05):
    "Bend it round the front of the ball."
    for v in o.data.vertices:
        d = math.hypot(v.co.x, v.co.z); lim = R*.93; k = math.sqrt(R*R-min(d, lim)**2); k -= max(0, d-lim)*lim/k; v.co.y -= k
    return o
def blob(balls, c, fine=.022, rounds=6):
    "Lumps of clay pressed into one."
    objs = [ball(b[3], b[0], b[1], b[2], "snow", b[4] if len(b) > 4 else (1, 1, 1)) for b in balls]; bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.object; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); o.modifiers.clear()
    m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = fine; m.use_smooth_shade = True; m = o.modifiers.new("s", "SMOOTH"); m.iterations = rounds; o = done(o); o.data.materials.clear(); return dress(o, c)
def fluffy(o, amp=.03, f=11, s=0, sub=1):
    "Curls all over, big ones and small ones, like fleece."
    o = done(o)
    if sub: m = o.modifiers.new("u", "SUBSURF"); m.levels = m.render_levels = sub; o = done(o)
    n = len(o.data.vertices); v = np.empty(n*3); q = np.empty(n*3); o.data.vertices.foreach_get("co", v); o.data.vertices.foreach_get("normal", q); v = v.reshape(-1, 3); q = q.reshape(-1, 3); w = v+(np.stack([noise(v*5, s+k) for k in (5, 6, 7)], -1)-.5)*.16
    big, _ = cells(w*f, s); small, _ = cells(w*f*2.1, s+9); v += q*(amp*np.sqrt(np.maximum(0, 1-(big/.95)**2))+amp*.24*np.sqrt(np.maximum(0, 1-(small/.95)**2))-amp*.6)[:, None]; o.data.vertices.foreach_set("co", v.ravel()); o.data.update(); return o
def fur(o, c, long=.07, n=26000, s=1, thick=.0055, messy=.35, fall=.25):
    "Short soft hair, the same all over, leaning a little this way and that in tufts."
    o = done(o); bpy.context.view_layer.update(); me = o.data; me.calc_loop_triangles(); M = np.array(o.matrix_world); V = np.array([v.co for v in me.vertices])@M[:3, :3].T+M[:3, 3]; Q = np.array([v.normal for v in me.vertices])@np.linalg.inv(M[:3, :3]); T = np.array([t.vertices for t in me.loop_triangles]); R = np.random.default_rng(s)
    A = np.linalg.norm(np.cross(V[T[:, 1]]-V[T[:, 0]], V[T[:, 2]]-V[T[:, 0]]), axis=1); t = T[R.choice(len(T), n, p=A/A.sum())]; u = np.sqrt(R.random(n))[:, None]; w = R.random(n)[:, None]; b = (1-u, u*(1-w), u*w); P = sum(k*V[t[:, i]] for i, k in enumerate(b)); N = sum(k*Q[t[:, i]] for i, k in enumerate(b)); N /= np.linalg.norm(N, axis=1, keepdims=True)
    lean = (np.stack([noise(P*9+40, s+k) for k in (1, 2, 3)], -1)-.5)*1.5+(R.random((n, 3))-.5)*messy*2; lean[:, 2] -= fall; D = N+lean*.55; D /= np.linalg.norm(D, axis=1, keepdims=True); L = (long*(.72+.5*R.random(n)))[:, None]; pts = np.stack([P+N*L*f*(1-f*.5)+D*L*f*f*.5+lean*L*.25*f*f for f in (0, .35, .7, 1)], 1)
    h = bpy.data.hair_curves.new("fur"); h.add_curves([4]*n); h.position_data.foreach_set("vector", pts.astype(np.float32).ravel()); h.attributes.new("radius", "FLOAT", "POINT").data.foreach_set("value", np.tile(np.array([1, .95, .75, .25], np.float32)*thick, n))
    m = c+" hair"
    special(m, C[c], .75, 0, 0, 1, .10); h.materials.append(mats[m]); e = bpy.data.objects.new("fur", h); bpy.context.collection.objects.link(e); return e
def leaf(L, W, c, curl=.10, fold=.30, th=.035, tip=1.0):
    "Lies along x from its stem, with a crease down the middle."
    u = np.linspace(0, 1, 40)[:, None]; v = np.linspace(-1, 1, 25)[None]; w = W*np.sin(math.pi*np.clip(u, 0, 1)**.80)**.85*(1-.25*u*tip); x = L*u*np.ones_like(v); y = v*w; z = L*curl*np.sin(u*math.pi*.9)*1.6-L*curl*.9*u*u+fold*np.abs(v)**1.3*w-.012*np.exp(-(v/.10)**2)*np.sin(math.pi*u)
    o = grid(np.stack([x, y, z], -1), c); m = o.modifiers.new("t", "SOLIDIFY"); m.thickness = th; m.offset = 0; m = o.modifiers.new("u", "SUBSURF"); m.levels = m.render_levels = 1; return o
def visor(R, out, c, z=.5, wide=62, droop=.12, side=.10, th=.05, ahead=.5):
    "The bill of a cap. It leaves the band, goes forward and bends down at the sides."
    s = np.linspace(-1, 1, 49)[:, None]; t = np.linspace(0, 1, 13)[None]; a = s*math.radians(wide); e = out*(1-np.abs(s)**2.6)**.62*t; x = R*np.sin(a)+e*np.sin(a)*(1-ahead); y = -R*np.cos(a)-e*(np.cos(a)*(1-ahead)+ahead)
    zz = z-droop*t**1.4*(1-np.abs(s)**2.6)-side*np.sin(a)**2; o = grid(np.stack([x, y, zz*np.ones_like(x)], -1), c); m = o.modifiers.new("t", "SOLIDIFY"); m.thickness = th; m.offset = 0; m = o.modifiers.new("b", "BEVEL"); m.width = th*.45; m.segments = 4; m.limit_method = "ANGLE"; return o
def put(f, at=(0, 0, 0), tip=0, roll=0, yaw=0, s=1):
    "Build it, then set it down: tip leans it towards you, roll to the right, yaw turns it round."
    before = set(bpy.data.objects); f(); new = [o for o in bpy.data.objects if o not in before and o.parent is None]; e = bpy.data.objects.new("e", None); bpy.context.collection.objects.link(e)
    for o in new: o.parent = e
    e.location = at; e.rotation_euler = tuple(math.radians(q) for q in (tip, roll, yaw)); e.scale = (s,)*3 if not isinstance(s, tuple) else s; return e
def worn(f, tip=0, roll=0, yaw=0):
    "On Pip: he hides what is behind him, and is not drawn."
    def g(): dot().is_holdout = True; put(f, (0, 0, PZ), tip, roll, yaw)
    return g
def around(a, z, R=1.0): a = math.radians(a); return (R*math.sin(a), -R*math.cos(a), z)
def star_shape(R, r, n=5): return [((R if i % 2 == 0 else r)*math.sin(i*math.pi/n), (R if i % 2 == 0 else r)*math.cos(i*math.pi/n)) for i in range(2*n)]
def pom(x, y, z, r, c="fleece", s=1): return fluffy(ball(r, x, y, z, c), r*.24, 1.55/r, s)
def band(z, h, t, c, r=None, k=2):
    "A cloth band that hugs the ball."
    f = lambda q: math.sqrt(max(0, 1-q*q)); lo, hi = z-h/2, z+h/2
    return spin([(f(lo)-.05, lo), (f(lo)+t*.8, lo-.005), (f(lo)+t, lo+h*.2), (f(z)+t*1.1, z), (f(hi)+t, hi-h*.2), (f(hi)+t*.8, hi+.005), (f(hi)-.05, hi)], c, k)

# ---- earned at work
def nightcap():
    pts = [(0, 0, .60), (0, 0, .86), (-.05, 0, 1.10), (-.24, -.03, 1.34), (-.58, -.08, 1.45), (-.91, -.13, 1.26), (-1.06, -.17, .88)]
    sweep(pts, [.77, .655, .47, .30, .205, .15, .10], ["bluebell", "linen"], n=300, pick=lambda t, a: int(t*10.5+.62) % 2)
    fluffy(sweep([around(a, .62, .76) for a in range(0, 360, 20)], .13, "fleece", (1.15, .9), closed=True, up=(0, 0, 1), n=200), .034, 8); pom(-1.08, -.18, .72, .165)
def tie():
    "A shirt collar with its two points, a small knot and a slim striped tie."
    spin([(.80, -.49), (.90, -.475), (.925, -.495), (.875, -.665), (.845, -.69), (.70, -.68)], "linen", 2); st = striped("tie", "royal", "honey", (.50, 0, .87), .135, .27, .1)
    for s in (-1, 1): o = flatshape([(s*.012, .035), (s*.20, .075), (s*.40, .085), (s*.315, -.215), (s*.255, -.225)], "snow", .075, .030, k=1, fine=.011); o.location = (0, -.955, -.475); o.rotation_euler = (math.radians(-8), 0, math.radians(s*10))
    blade = flatshape([(-.045, 0), (.045, 0), (.106, -.345), (0, -.440), (-.106, -.345)], st, .07, .028, k=1, fine=.009); blade.location = (0, -1.0, -.555); blade.rotation_euler = (math.radians(3), 0, 0)
    o = flatshape([(-.082, .058), (.082, .058), (.050, -.068), (-.050, -.068)], "royal", .12, .042, k=2, fine=.010); o.location = (0, -1.03, -.505)
def pencil():
    def f():
        cyl(.115, .92, 0, 0, -.40, "pencil", .018, n=6); cyl(.115, .20, 0, 0, .52, "peach", .0, r2=.045, n=48); cyl(.052, .10, 0, 0, .70, "char", .0, r2=.006, n=32)
        cyl(.118, .13, 0, 0, -.52, steel(), .02); ring(.118, .014, 0, 0, -.485, steel(), "z"); ring(.118, .014, 0, 0, -.435, steel(), "z"); cyl(.110, .16, 0, 0, -.67, "rosy", .045)
    put(f, (.77, -.38, .76), roll=-50, tip=6, yaw=0, s=1.12)
def monocle():
    "Dark lines along the gold and a dark cord through the chain, or it is lost on a gold or a butter Pip."
    y = -1.05; ring(.268, .050, .27, y, -.03, shiny()); ring(.324, .021, .27, y+.03, -.03, "choc"); ring(.212, .015, .27, y+.01, -.03, "choc")
    o = cyl(.25, .02, .27, y+.01, -.03, tint("lens", (.86, .94, 1), .10), .0, axis="y")
    for a, b, w in ((112, 150, .020),): sweep([(.27+.165*math.cos(math.radians(k)), y-.03, -.03+.165*math.sin(math.radians(k))) for k in range(a, b+1, 6)], w, "snow")
    def on_it(t, out): x = .545+.32*t; z = -.115-.50*t**1.5-.10*math.sin(t*math.pi); return (x, -math.sqrt(max(.02, 1.02-x*x-z*z))-out, z)
    sweep([on_it(k/12, .0) for k in range(13)], .052, "choc")
    for k in range(9): ball(.038, *on_it(k/8, .045), shiny())
    ball(.078, .885, -.38, -.655, "choc"); ball(.060, .885, -.43, -.655, shiny())
def briefcase():
    def f():
        box(.76, .26, .50, 0, 0, 0, "leather", .06); box(.775, .275, .035, 0, 0, .30, "choc", .012); box(.70, .02, .17, 0, -.128, .32, "leather", .01)
        for x in (-.21, .21): box(.10, .045, .13, x, -.135, .245, shiny(), .02)
        for x in (-.335, .335):
            for z in (.0, .40): box(.11, .28, .10, x, 0, z, "choc", .04)
        sweep([(-.15, 0, .49), (-.145, 0, .58), (-.08, 0, .635), (.08, 0, .635), (.145, 0, .58), (.15, 0, .49)], .034, "choc")
        for x in (-.15, .15): ball(.045, x, 0, .50, shiny())
    put(f, (1.0, -.80, -1), yaw=-14)
def trapper():
    spin([(.84, .66), (.88, .70), (.86, .88), (.74, 1.14), (.48, 1.32), (.20, 1.38), (0, 1.385)], "brick", 3, 144)
    b = mats["brick"].node_tree; g = b.nodes.new("ShaderNodeNewGeometry"); ch = b.nodes.new("ShaderNodeTexChecker"); ch.inputs["Scale"].default_value = 4.6; ch.inputs["Color1"].default_value = (*lin(C["brick"]), 1); ch.inputs["Color2"].default_value = (*lin(C["brickd"]), 1)
    mp = b.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1, .001, 1); mp.inputs["Location"].default_value = (.5, 0, .03); b.links.new(g.outputs["Position"], mp.inputs[0]); b.links.new(mp.outputs[0], ch.inputs["Vector"]); b.links.new(ch.outputs["Color"], b.nodes["Principled BSDF"].inputs["Base Color"])
    fur(sweep([around(a, .64+.05*math.cos(math.radians(a*1.2)), .885) for a in range(-76, 77, 8)], [.10]+[.165]*18+[.10], "fur", (1.15, .50), up=(0, 0, 1), n=120, seg=48), "fur", .055, 34000)
    for s in (-1, 1): fur(sweep([around(s*72, .64, .92), around(s*73, .42, 1.0), around(s*73, .18, 1.06), around(s*73, .02, 1.07)], [.13, .195, .215, .20], "fur", (1.0, .48), up=(s, -.2, 0), n=70, seg=48), "fur", .055, 24000, 3)
def books():
    def f():
        z = 0
        for w, d, h, c, a, x in ((.80, .50, .17, "bluebell", 4, 0), (.70, .46, .14, "honey", -9, .02), (.74, .47, .19, "wine", 7, -.02), (.58, .40, .13, "mint", -14, .01)):
            def g(w=w, d=d, h=h, c=c):
                t = .032; box(w-.05, d-.05, h-2*t+.01, .005, .02, t-.005, "cream", .012); box(w, d, t, 0, 0, 0, c, .014); box(w, d, t, 0, 0, h-t, c, .014); o = cyl(h/2, w, 0, -d/2+.012, h/2, c, .012, axis="x"); o.scale = (1, .42, 1)
                for q in (-.30, .30): o = cyl(h/2+.004, .035, q*w, -d/2+.012, h/2, "snow", .004, axis="x"); o.scale = (1, .44, 1)
            put(g, (x, 0, z), yaw=a); z += h
    put(f, (1.0, -.78, -1), yaw=0)
def goggle_line(w, h, n=64, notch=.0, p=3.2, R=1.10):
    out = []
    for i in range(n):
        t = 2*math.pi*i/n; c, s = math.cos(t), math.sin(t); u = w*math.copysign(abs(c)**(2/p), c); v = h*math.copysign(abs(s)**(2/p), s); v += notch*math.exp(-(u/.11)**2) if s < 0 else 0
        out.append((R*math.sin(u/R), -R*math.cos(u/R), v))
    return out
def labgoggles():
    L = goggle_line(.60, .285, 72, .13); o = sweep(L, .068, "teal", (1, 1.25), closed=True, up=(0, -1, 0), n=220)
    q = np.array(L); mid = np.array([0, 0, 0.]); g = []
    for t in np.linspace(0, 1, 9): p = q.copy(); p[:, 0] = q[:, 0]*t; p[:, 2] = q[:, 2]*t; p[:, 1] = -np.sqrt(1.10**2-p[:, 0]**2); g.append(p)
    grid(np.array(g), tint("visor", (.70, .93, 1), .20), cv=True)
    sweep([(.36, -1.075, .19), (.44, -1.06, .185), (.505, -1.02, .15), (.525, -1.0, .08)], [.012, .022, .022, .012], tint("glint", (1, 1, 1), .8))
    for s in (-1, 1): sweep([around(s*a, 0, 1.035) for a in (36, 52, 68, 84, 100)], .085, "char", (1, .35), up=(s, 0, 0)); box(.09, .10, .20, *[around(s*37, 0, 1.07)[k] for k in (0, 1)], -.10, "teald", .03, rz=math.radians(s*37))
    for x in (-.30, .30): cyl(.045, .06, x, -1.06, .325, "teald", .012)
def headphones():
    a = np.radians(np.linspace(8, 172, 15)); sweep([(1.135*math.cos(t), 0, 1.15*math.sin(t)) for t in a], [.055]*3+[.085]*9+[.055]*3, "indigo", (1.5, .62), up=(1, 0, 0), n=110)
    a = np.radians(np.linspace(50, 130, 9)); sweep([(1.09*math.cos(t), 0, 1.105*math.sin(t)) for t in a], .085, "cream", (1.35, .55), up=(1, 0, 0))
    for s in (-1, 1):
        def f():
            o = ring(.235, .125, 0, 0, 0, "cream", axis="z"); cyl(.25, .10, 0, 0, -.05, "cream", .02); cyl(.335, .15, 0, 0, .07, "indigo", .06, r2=.30); cyl(.20, .05, 0, 0, .20, "honey", .02)
        put(f, (s*1.02, -.06, .0), roll=s*90)
def sweatband():
    f = lambda z: math.sqrt(1-z*z); st = striped("terry", "snow", "royal", (0, 0, 1), .40, .18, -.96)
    fluffy(spin([(f(.26)-.06, .26), (f(.26)+.055, .25), (f(.30)+.095, .29), (f(.42)+.105, .42), (f(.54)+.095, .55), (f(.58)+.055, .59), (f(.58)-.06, .58)], st, 3, 200), .008, 26, 0, 1)
def captain():
    spin([(.70, .56), (.80, .56), (.815, .66), (.80, .94), (.76, .98)], "marine", 2)
    def wave(r, z, a): return r*(1+.03*np.clip((r-.70)/.4, 0, 1)), z-.17*r*np.sin(a)
    spin([(.66, .84), (.86, .85), (1.01, .93), (1.08, 1.05), (.99, 1.17), (.60, 1.24), (.25, 1.25), (0, 1.25)], "linen", 3, wave=wave)
    for z in (.60, .665): ring(.812, .024, 0, 0, z, shiny(), "z")
    visor(.80, .42, "char", .575, 64, .30, .05, .06, .55)
    def f():
        ring(.050, .022, 0, 0, .165, shiny()); sweep([(0, 0, .12), (0, 0, -.13)], .028, shiny()); sweep([(-.080, 0, .07), (.080, 0, .07)], .023, shiny()); sweep([(-.140, 0, -.01), (-.10, 0, -.105), (0, 0, -.145), (.10, 0, -.105), (.140, 0, -.01)], .030, shiny())
    put(f, (0, -.865, .845), tip=-3, s=.95)
def bowler():
    def wave(r, z, a): k = np.maximum(0, r-.80)/.32; return r*(1+.0*k), z+.085*k*np.cos(a)**2-.03*k*np.sin(a)**2
    spin([(.60, .60), (.96, .60), (1.12, .63), (1.18, .71), (1.12, .77), (1.04, .70), (.90, .66), (.74, .67), (.745, .90), (.72, 1.14), (.56, 1.33), (.28, 1.40), (0, 1.405)], "char", 3, wave=wave)
    spin([(.70, .665), (.765, .67), (.765, .835), (.70, .84)], "honey", 1)
def beret():
    def wave(r, z, a): k = np.clip((r-.45)/.6, 0, 1); return r*(1+.030*np.cos(3*a+1)*k+.018*np.cos(7*a)*k), z+.025*k*np.cos(4*a+.5)
    o = spin([(.62, .64), (.72, .66), (.96, .72), (1.10, .86), (1.06, 1.03), (.80, 1.17), (.40, 1.235), (0, 1.24)], "wine", 3, 160, wave=wave)
    for v in o.data.vertices: k = max(0, v.co.z-.66); v.co.x += .30*k; v.co.z -= .17*k*v.co.x/.6
    spin([(.62, .56), (.755, .56), (.77, .66), (.62, .69)], "brickd", 2); sweep([(.17, 0, 1.18), (.18, 0, 1.26), (.23, 0, 1.32)], [.040, .036, .034], "wine")
def chef():
    spin([(.60, .58), (.73, .58), (.745, .70), (.755, .94), (.70, .98)], "linen", 2)
    for i in range(30): a = i*2*math.pi/30; rod((.742*math.cos(a), .742*math.sin(a), .67), (.752*math.cos(a), .752*math.sin(a), .93), .015, "linen")
    L = [(0, 0, 1.24, .55, (1, 1, .80))]+[(.55*math.cos(a), .55*math.sin(a), 1.17, .355) for a in (i*2*math.pi/7-math.pi/2 for i in range(7))]+[(.27*math.cos(a), .27*math.sin(a), 1.36, .30) for a in (i*2*math.pi/5-math.pi/2+.5 for i in range(5))]
    blob(L, "linen", .02, 4)
def sprout():
    sweep([(0, 0, .90), (.025, 0, 1.04), (.0, 0, 1.20)], [.075, .058, .060], "fresh")
    put(lambda: leaf(.86, .33, "fresh", .13, .20, .05), (.0, 0, 1.17), roll=-24, yaw=-12, tip=44); put(lambda: leaf(.70, .28, "fresh", .13, .20, .05), (.0, 0, 1.17), roll=-34, yaw=192, tip=-44)
def stetho():
    "The tube comes round him from both sides in one deep loop, and the round piece hangs where it joins. Deep, so it never looks like a smile."
    c = "teal"; way = ((150, .02, 1.0), (118, .0, 1.02), (90, -.08, 1.03), (68, -.24, 1.02), (46, -.42, .99), (25, -.575, .96), (9, -.645, .94)); sweep([around(-a, z, r) for a, z, r in way]+[around(a, z, r) for a, z, r in way[::-1]], .062, c, n=220)
    ball(.095, 0, -.95, -.655, "teald", (1.1, 1, 1)); sweep([(0, -.96, -.66), (.01, -.99, -.72), (.03, -1.0, -.78)], .060, c)
    def f(): cyl(.190, .11, 0, 0, 0, steel(), .04, axis="y"); cyl(.138, .05, 0, -.06, 0, "snow", .02, axis="y"); ring(.138, .014, 0, -.075, 0, steel())
    put(f, (.035, -1.04, -.835), tip=-4)
def wig():
    spin([(.86, .44), (.93, .50), (.90, .74), (.72, 1.0), (.42, 1.16), (0, 1.20)], "curl", 3)
    for s in (-1, 1):
        for k, (x, z, y) in enumerate(((.80, .55, -.42), (.915, .30, -.40), (.965, .035, -.38), (.945, -.23, -.38))): curlroll((s*x, y, z), .19, .142)
    for r_, z, n, q in ((.90, .60, 7, .15), (.80, .84, 6, .15), (.58, 1.05, 5, .15)):
        for k in range(n): a = -62+124*k/(n-1); p = around(a, z, r_); put(lambda: sweep([(-.075, 0, 0), (0, -.02, 0), (.075, 0, 0)], .118, "curl"), p, yaw=a)
def curlroll(p, L, r):
    "One sausage curl, lying front to back, with its spiral showing."
    def f():
        sweep([(0, -L, 0), (0, 0, 0), (0, L, 0)], r, "curl", up=(0, 0, 1)); pts = [(r*.74*(1-t)*math.cos(9.5*t), -L-r*.66-r*.30*t, r*.74*(1-t)*math.sin(9.5*t)) for t in np.linspace(0, 1, 26)]; sweep(pts, .017, "fur", n=80, seg=12)
    put(f, p)
def mask():
    "Half a mask with a gold edge."
    out = [(0, .235), (.16, .285), (.36, .33), (.56, .345), (.70, .30), (.745, .16), (.71, -.02), (.62, -.19), (.46, -.305), (.28, -.31), (.13, -.22), (0, -.115)]; out = out+[(-x, z) for x, z in out[-2:0:-1]]; line = soft(out, 2, True)
    def hole(s, r=.20): return [(s*.275+r*1.02*math.cos(t), -.02+r*math.sin(t)) for t in np.linspace(0, 2*math.pi, 48, endpoint=False)]
    drape(flatshape(line, "violet", .07, .030, [hole(-1), hole(1)], fine=.014), 1.06)
    def on_it(L, R=1.10): return [(x, -math.sqrt(R*R-min(.97, x*x+z*z)), z) for x, z in L]
    sweep(on_it(line), .032, shiny(), closed=True, n=260, seg=16)
    for s in (-1, 1): sweep(on_it(hole(s, .212)[::2]), .020, shiny(), closed=True, n=140, seg=12)
    for s in (-1, 1): ball(.036, *on_it([(s*.615, .22)])[0], shiny())
def cap():
    o = spin([(.84, .46), (.905, .47), (.91, .62), (.86, .88), (.68, 1.12), (.38, 1.265), (0, 1.30)], ["royal", "snow"], 3, 144)
    for q in o.data.polygons: v = q.center; a = math.degrees(math.atan2(v.x, -v.y)); q.material_index = 1 if abs(a) < 58 and v.z > .0 else 0
    for a in (-120, -58, 0, 58, 120, 180): P = [around(a, z, r+.004) for r, z in ((.906, .50), (.908, .62), (.862, .87), (.69, 1.105), (.40, 1.255), (.02, 1.30))]; sweep(P, .010, "stone" if abs(a) < 59 else "royald", seg=10)
    ball(.06, 0, 0, 1.31, "royal", (1, 1, .6)); visor(.90, .56, "royal", .52, 62, .30, .10, .065, .7)
    o = flatshape(star_shape(.125, .062), "honey", .05, .018, k=1, fine=.01); o.location = (0, -.905, .76); o.rotation_euler = (math.radians(-20), 0, 0)
def over(profile, x, top=0):
    "The line over a turned shape from front to back, x to the side of the middle."
    p = soft(profile, 3); p = p[p[:, 0] >= abs(x)]; half = [(x, -math.sqrt(max(0, r*r-x*x)), z) for r, z in p]; return half+[(x, -b, c) for x, b, c in half[::-1]]
def hardhat():
    D = [(.94, .60), (.93, .74), (.84, 1.00), (.62, 1.22), (.32, 1.325), (0, 1.35)]
    spin([(.86, .46), (1.05, .435), (1.09, .475), (1.05, .515), (.95, .53)]+D, "hard", 3); visor(.95, .30, "hard", .475, 66, .10, .02, .08, .5)
    for x, w in ((0, .095), (-.30, .06), (.30, .06)): L = over(D, x)[2:-2]; L = L[::3]+[L[-1]]; sweep(L, w, "hard", (1, .55), up=(0, -1, 0), n=120)
# ---- from worlds and holidays
def earmuffs():
    a = np.radians(np.linspace(10, 170, 13)); sweep([(1.12*math.cos(t), 0, 1.11*math.sin(t)) for t in a], .080, "bluebell", (1.3, .65), up=(1, 0, 0), n=100)
    for s in (-1, 1): put(lambda: fur(ball(.285, 0, 0, 0, "linen", (1, .74, 1)), "white2", .085, 34000, 2, fall=.12), (s*1.035, -.40, .02), yaw=s*50)
def lollipop():
    def f():
        for ph, c in ((0, "berry"), (math.pi, "snow")):
            pts = [((.045+.0505*t/math.pi)*math.cos(t+ph), 0, (.045+.0505*t/math.pi)*math.sin(t+ph)) for t in np.linspace(.0, 2*math.pi*3.35, 90)]; sweep(pts, [.052]*86+[.045, .036, .026, .016], c, n=360, seg=20, up=(0, -1, 0), flat=(1, 1.55))
        rod((0, .02, -.36), (0, .02, -.96), .046, "linen"); ball(.046, 0, .02, -.96, "linen")
        for s in (-1, 1): sweep([(s*.03, -.05, -.50), (s*.12, -.07, -.44), (s*.21, -.06, -.46), (s*.20, -.05, -.56), (s*.10, -.06, -.555), (s*.03, -.05, -.51)], [.03, .042, .046, .046, .042, .03], "honey", (1.3, .6), n=60, seg=20)
        ball(.055, 0, -.07, -.505, "honey", (1, .8, 1))
    put(f, (1.03, -.62, -.04), roll=5)
def rainhat():
    def wave(r, z, a):
        k = np.clip((r-.86)/.40, 0, 1); b = np.maximum(0, np.sin(a))**1.5; return r*(1+.16*k*b), z-.07*k-.09*k*np.cos(a)**2-.20*k*b+.020*k*np.cos(6*a)
    spin([(.76, .50), (.92, .50), (1.20, .42), (1.26, .43), (1.22, .47), (.96, .60), (.91, .72), (.84, .96), (.62, 1.18), (.32, 1.29), (0, 1.31)], "rain", 3, 160, wave=wave)
    for i in range(6): sweep([around(i*60, z, r) for r, z in ((.935, .66), (.89, .83), (.80, 1.01), (.60, 1.195), (.32, 1.295), (.02, 1.315))], .024, "hard", seg=12)
    ring(.935, .034, 0, 0, .60, "hard", "z"); ball(.085, 0, 0, 1.32, "hard", (1, 1, .7))
def blossom(c, m, r=.15):
    def f():
        for i in range(5): a = i*2*math.pi/5+.3; ball(r*.56, r*.60*math.cos(a), 0, r*.60*math.sin(a), c, (1, .48, 1))
        ball(r*.36, 0, -r*.24, 0, m, (1, .7, 1))
    return f
def flowercrown():
    sweep([around(a, .60, .83) for a in range(0, 360, 20)], .06, "freshd", closed=True, up=(0, 0, 1), n=140)
    for a, c, m, r, u in ((-3, "petal", "honey", .250, .03), (-32, "snow", "honey", .200, -.02), (28, "lilacs", "snow", .205, -.02), (-60, "lilacs", "snow", .215, .02), (57, "honey", "wine", .205, .02), (-90, "petal", "honey", .20, 0), (88, "snow", "honey", .21, .01), (130, "petal", "honey", .20, 0), (-130, "snow", "honey", .20, 0), (180, "lilacs", "snow", .20, 0)):
        put(blossom(c, m, r), around(a, .62+u, .90), tip=-24, yaw=a)
    for a, t, q in ((-17, 205, -.09), (13, -28, -.08), (-46, 25, .10), (43, 152, .11), (-76, 205, -.08), (72, -28, -.08), (14, 150, .13), (-19, 30, .13)): x, y, z = around(a, .60, .90); put(lambda: leaf(.27, .10, "fresh", .1, .2, .035), (x, y, z+q), roll=-t, yaw=a, tip=10)
def aviator():
    band(.60, .19, .042, "leather", k=2)
    for s in (-1, 1):
        def f():
            ring(.235, .062, 0, 0, 0, shiny()); cyl(.235, .10, 0, .05, 0, "choc", .02, axis="y"); o = ball(.225, 0, -.01, 0, special("bluelens", (.42, .74, .96), .08, 0, 1, 1, .10), (1, .28, 1)); sweep([(-.12, -.075, .02), (-.075, -.072, .095), (.0, -.065, .13)], .021, "snow")
        put(f, around(s*22.5, .635, .88), yaw=s*22.5, tip=-28, s=1.14)
    box(.13, .09, .085, 0, -.89, .60, "choc", .03)
def specs(shape, c, lens, z=-.03, R=1.10, r=.052, bridge=.05):
    "Chunky glasses: a frame around each eye, glass in it, and arms that go back."
    for s in (-1, 1):
        L = [(s*x, -math.sqrt(R*R-(s*x)**2), z+q) for x, q in shape]; sweep(L, r, c, (1, 1.2), closed=True, n=200, seg=24); q = np.array(L); m = q.mean(0); g = [m+(q-m)*t for t in np.linspace(0, 1, 7)]; grid(np.array(g), lens, cv=True)
    return R
def arm(s, a, z, c):
    "Thin, from the edge of the frame round the side of his head."
    sweep([around(s*q, z-.0006*(q-a), r) for q, r in ((a-2, 1.10), (a+8, 1.065), (a+22, 1.035), (a+38, 1.02), (a+56, 1.01))], [.030, .027, .023, .021, .020], c, (1, .7), up=(s, 0, 0)); ball(.036, *around(s*(a-1), z, 1.105), c)
def shades():
    c = special("lacquer", (.10, .10, .14), .2, 0, .9); S = [(.062, .17), (.072, .245), (.32, .265), (.63, .255), (.69, .19), (.665, -.07), (.545, -.295), (.30, -.315), (.112, -.19)]; S = [tuple(q) for q in soft(S, 2, True)]
    specs(S, c, tint("smoke", (.09, .08, .14), .60), -.035, 1.10, .052); sweep([(-.05, -1.10, .145), (0, -1.11, .155), (.05, -1.10, .145)], .044, c)
    for s in (-1, 1): arm(s, 41, .165, c); sweep([(s*.55-.035, -1.02, .085), (s*.55+.035, -1.025, .145)], .018, tint("glint", (1, 1, 1), .75))
def ranger():
    def wave(r, z, a):
        k = np.clip((z-.78)/.45, 0, 1)*np.clip(r/.3, 0, 1); d = np.zeros_like(a)
        for t in (45, 135, 225, 315): d += np.exp(-((np.mod(a-math.radians(t)+math.pi, 2*math.pi)-math.pi)/.36)**2)
        b = np.clip((r-.80)/.45, 0, 1); return r*(1-.40*k*d), z+.05*b*np.cos(a)**2-.03*b*np.sin(a)**2
    spin([(.60, .60), (1.22, .575), (1.26, .60), (1.22, .63), (.76, .66), (.735, .74), (.70, .98), (.60, 1.24), (.36, 1.42), (.14, 1.47), (0, 1.475)], "khaki", 3, 160, wave=wave)
    spin([(.70, .655), (.775, .66), (.765, .80), (.70, .80)], "choc", 1); o = flatshape(star_shape(.125, .065), shiny(), .06, .022, k=1, fine=.01); o.location = (0, -.80, .80); o.rotation_euler = (math.radians(-8), 0, 0)
def helmet():
    g = see_through("bubble", (.72, .88, 1), .04, 1.0, .35); o = ball(1.235, 0, 0, .10, g); m = done(o); b = bmesh.new(); b.from_mesh(m.data); bmesh.ops.delete(b, geom=[v for v in b.verts if v.co.z < -.66], context="VERTS"); b.to_mesh(m.data); b.free()
    ring(.985, .105, 0, 0, -.68, "snow", "z"); ring(1.0, .052, 0, 0, -.565, "bluebell", "z")
    sweep([(-.78, -.50, .72), (-.62, -.52, .90), (-.42, -.52, 1.04)], [.02, .034, .02], tint("glint", (1, 1, 1), .8)); ball(.034, -.86, -.48, .60, tint("glint", (1, 1, 1), .8))
    for s in (1,): cyl(.10, .08, .56, -.0, 1.18, "snow", .03); sweep([(.56, 0, 1.22), (.58, 0, 1.38), (.60, 0, 1.50)], .026, "snow"); ball(.072, .605, 0, 1.55, "honey")
def apple():
    sweep([(0, 0, .90), (.02, 0, 1.10), (.07, 0, 1.28), (.17, 0, 1.44)], [.060, .060, .070, .095], "choc"); put(lambda: leaf(.84, .30, "fresh", .16, .20, .045), (.05, -.02, 1.12), roll=-20, yaw=-10, tip=40)
def shroom():
    def wave(r, z, a): return r, z+.02*np.cos(5*a)*np.clip(r-.8, 0, 1)
    spin([(.60, .40), (.92, .29), (1.08, .31), (1.14, .40), (1.02, .47)], "cream", 3); spin([(1.05, .40), (1.16, .42), (1.185, .52), (1.14, .74), (.96, 1.06), (.66, 1.28), (.32, 1.375), (0, 1.39)], "cherry", 3)
    def at(a, z, s):
        prof = soft([(1.05, .40), (1.16, .42), (1.185, .52), (1.14, .74), (.96, 1.06), (.66, 1.28), (.32, 1.375), (0, 1.39)], 3); i = int(np.argmin(np.abs(prof[4:, 1]-z)))+4; r, zz = prof[i]; t = prof[min(i+1, len(prof)-1)]-prof[i-1]; n = Vector((t[1]*math.sin(math.radians(a)), -t[1]*math.cos(math.radians(a)), -t[0])).normalized(); o = ball(s, *around(a, zz, r), "snow", (1, 1, .32)); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = n.to_track_quat("Z", "Y")
    for a, z, s in ((-14, .92, .20), (30, 1.12, .15), (42, .70, .17), (-52, .72, .155), (-48, 1.17, .13), (12, .60, .10), (76, .92, .16), (-84, .95, .16), (-24, 1.33, .13), (80, .58, .09), (-28, .565, .075)): at(a, z, s)
def conductor():
    st = lambda i, j: (j // 4) % 2
    def puff(r, z, a): return r*(1+.018*np.cos(24*a)*np.clip((z-.85)/.2, 0, 1)*np.clip(r/.5, 0, 1)), z
    spin([(.72, .84), (.90, .86), (1.02, .97), (1.02, 1.10), (.88, 1.20), (.45, 1.24), (0, 1.245)], ["snow", "denim"], 3, 192, pick=st, wave=puff); spin([(.70, .58), (.80, .585), (.815, .72), (.80, .87), (.70, .88)], "denim", 2)
    visor(.80, .44, "denim", .60, 64, .30, .05, .065, .55); cyl(.115, .05, 0, -.825, .745, shiny(), .02, axis="y"); ring(.085, .012, 0, -.855, .745, shiny())
def santa():
    pts = [(0, 0, .60), (0, 0, .88), (.05, 0, 1.14), (.25, -.03, 1.36), (.58, -.08, 1.40), (.88, -.13, 1.18), (1.03, -.17, .86)]; sweep(pts, [.78, .68, .53, .37, .26, .17, .10], "cherry", n=150)
    fur(sweep([around(a, .62, .78) for a in range(0, 360, 20)], .125, "linen", (1.1, .85), closed=True, up=(0, 0, 1), n=180), "white2", .062, 60000, 1, fall=.15); fur(ball(.140, 1.05, -.18, .72, "linen"), "white2", .070, 16000, 2, fall=.12)
def witch():
    def wave(r, z, a): k = np.clip((r-.78)/.5, 0, 1); return r*(1+.03*k*np.cos(3*a)), z+.055*k*np.cos(2*a+.6)+.03*k*np.cos(3*a+1)
    spin([(.55, .64), (1.20, .60), (1.30, .625), (1.20, .665), (.72, .70), (.60, .72)], "plum", 3, 160, wave=wave); sweep([(0, 0, .62), (0, 0, .84), (.02, 0, 1.08), (.05, 0, 1.28), (.20, -.03, 1.46), (.42, -.08, 1.50), (.58, -.12, 1.40)], [.76, .62, .43, .28, .17, .095, .045], "plum", n=150)
    spin([(.60, .70), (.765, .70), (.69, .86), (.55, .87)], "honey", 1); o = flatshape([(-.145, -.115), (.145, -.115), (.145, .115), (-.145, .115)], "snow", .06, .022, [[(-.080, -.055), (.080, -.055), (.080, .055), (-.080, .055)]], fine=.010); o.location = (0, -.755, .785); o.rotation_euler = (math.radians(-24), 0, 0)
def bunny():
    def ear(line, w, d):
        P = smooth_line(line, 30); r = [w*max(.02, 1-abs((q-.52)/(.48 if q > .52 else .80))**2.6)**.5 for q in np.linspace(0, 1, 30)]; sweep(P, r, "linen", (1, .40), n=110, caps=False)
        q = P[4:-3]+np.array(d)*.075; sweep(q, [w*.62*max(.02, 1-abs(2*u-1)**2.6)**.5 for u in np.linspace(0, 1, len(q))], "petal", (1, .34), n=100, caps=False)
    ear([(-.28, 0, .80), (-.36, 0, 1.08), (-.43, 0, 1.38), (-.45, 0, 1.70)], .205, (0, -1, 0))
    ear([(.28, 0, .80), (.36, 0, 1.06), (.47, -.04, 1.30), (.68, -.12, 1.42), (.90, -.20, 1.28), (.99, -.24, 1.02)], .205, (0, -1, 0))
def hearts():
    S = [(.335+.0190*16*math.sin(t)**3, .040+.0190*(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))) for t in np.linspace(0, 2*math.pi, 44, endpoint=False)]; c = special("candy", (.72, .02, .32), .2, 0, .9)
    specs(S, c, tint("rosy glass", (1, .55, .70), .34), -.03, 1.10, .052)
    for s in (-1, 1): arm(s, 37, .12, c); sweep([(s*.485-.028, -1.06, .10), (s*.485+.028, -1.065, .15)], .016, tint("glint", (1, 1, 1), .8))

ON = dict(nightcap=(nightcap, -3, -5), tie=(tie,), pencil=(pencil,), monocle=(monocle,), briefcase=(briefcase,), trapper=(trapper, -4, 0), books=(books,), labgoggles=(labgoggles,), headphones=(headphones, -4, 0), sweatband=(sweatband, 0, 6), captain=(captain, -2, 8), bowler=(bowler, -4, 9),
    beret=(beret, -4, 9), chef=(chef, -4, 7), sprout=(sprout, 0, 5), stetho=(stetho,), wig=(wig, -3, 0), mask=(mask,), cap=(cap, -6, 8, 20), hardhat=(hardhat, -5, 8), earmuffs=(earmuffs, -3, 0), lollipop=(lollipop,), rainhat=(rainhat, -4, 8), flowercrown=(flowercrown, 4, 7), aviator=(aviator, -2, 7),
    shades=(shades,), ranger=(ranger, -5, 8), helmet=(helmet,), apple=(apple, 0, 4), shroom=(shroom, -5, 7), conductor=(conductor, -3, 8), santa=(santa, -3, 5), witch=(witch, -5, 6), bunny=(bunny, 0, 0), hearts=(hearts,))
THINGS.update({f"wear-{n}": worn(*v) for n, v in ON.items()})
