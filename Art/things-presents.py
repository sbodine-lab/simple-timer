"""The things in Pip's presents. Loaded by make-icons.py, which gives it the ball, the camera and the light.
Everything here is made around a ball of size 1 at the middle (0,0,0), Pip facing -y. seat() then puts it on him, tipped a little.
Room: x -1.36 to 1.36. Hats may reach 1.7 up. All other things stay under 1.17, and nothing goes below -1.0 as the camera sees it,
because the app leaves out the air above when there is no hat, and what is under Pip's floor line."""
import bmesh, random
from mathutils import Matrix, noise
V = Vector
P = dict(teal=(.10,.50,.54), royal=(.21,.36,.86), deep=(.13,.23,.68), marigold=(1,.64,.13), sun=(1,.80,.26), steel=(.70,.74,.80), caramel=(.80,.50,.27), cocoa=(.36,.22,.17), frog=(.40,.72,.34), frogl=(.62,.85,.47),
    indigo=(.26,.27,.66), aubergine=(.25,.18,.30), haloglow=(1,.74,.22), lens=(1,1,1), glint=(1,1,1), starlens=(1,.86,.40), starrim=(1,.71,.07), starline=(.52,.27,.08), ruby=(.88,.10,.26), pearl=(1,.96,.93), smoke=(.36,.33,.42), screen=(.12,.13,.20),
    eyeglow=(.55,1,.85), flame=(1,.50,.10), flamel=(1,.84,.36), terracotta=(.87,.44,.28), cactus=(.24,.60,.40), violet=(.56,.38,.93), denim=(.20,.36,.72), tort=(.34,.18,.13), mint=(.36,.76,.64), snow=(1,.995,.99),
    cream=(.98,.90,.79), ink=(.17,.13,.18), gold=(1,.72,.20), rose=(1,.55,.60), straw=(.97,.80,.48), yolk=(1,.80,.20), beak=(1,.52,.10), horn=(.98,.91,.78), feather=(.97,.97,1), feather2=(.80,.87,.98), feather3=(.62,.74,.95),
    canvas=(.95,.60,.22), leather=(.50,.30,.20), milk=(.97,.95,.93), shell=(.72,.42,.80), snailskin=(.99,.84,.66), petal=(.96,.91,.90), cherry=(.93,.14,.24))
LOOK = dict(gold=dict(Roughness=.25, Metallic=.25), haloglow={"Emission Strength": .35, "Roughness": .3}, lens=dict(Alpha=.16, Roughness=.05), glint=dict(Alpha=.55), starlens=dict(Alpha=.09, Roughness=.05),
    pearl={"Roughness": .16, "Coat Weight": 1, "Coat Roughness": .06}, tort=dict(Roughness=.2), ink=dict(Roughness=.3), eyeglow={"Emission Strength": 1.0}, flame={"Emission Strength": .5}, flamel={"Emission Strength": .7},
    **{n: {"Roughness": .6, "Coat Weight": .04, "Specular IOR Level": .25} for n in ("teal", "aubergine")}, violet={"Roughness": .32, "Coat Weight": .12, "Specular IOR Level": .35}, steel=dict(Roughness=.28, Metallic=.15), screen=dict(Roughness=.15), ruby={"Roughness": .12, "Coat Weight": 1, "Coat Roughness": .05})

# ---- tools
def mat(n):
    k = "presents " + n
    if k not in mats:
        m = bpy.data.materials.new(k); m.use_nodes = True; i = m.node_tree.nodes["Principled BSDF"].inputs; col = (*lin(P.get(n) or C[n]), 1)
        i["Base Color"].default_value = col; i["Emission Color"].default_value = col; i["Emission Strength"].default_value = 0
        i["Roughness"].default_value = .45; i["Coat Weight"].default_value = .25; i["Coat Roughness"].default_value = .25
        for a, b in LOOK.get(n, {}).items(): i[a].default_value = b
        mats[k] = m
    return mats[k]
def mesh(vs, fs, c, index=None, thick=0):
    "c: a color, or several with index giving the one for each face. thick makes cloth out of a surface."
    me = bpy.data.meshes.new("m"); me.from_pydata([tuple(v) for v in vs], [], fs)
    for n in ([c] if isinstance(c, str) else c): me.materials.append(mat(n))
    if index: me.polygons.foreach_set("material_index", index)
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    if thick:
        m = o.modifiers.new("t", "SOLIDIFY"); m.thickness = thick; m.offset = 0
        m = o.modifiers.new("r", "BEVEL"); m.width = thick*.45; m.segments = 4; m.limit_method = "ANGLE"; m.angle_limit = math.radians(50)
    return o
def grid(f, nu, nv, c, roundu=False, col=None, thick=0):
    "A surface from f(i, j). roundu joins the last column to the first."
    vs = [f(i, j) for j in range(nv) for i in range(nu)]; fs = []; ix = []
    for j in range(nv-1):
        for i in range(nu if roundu else nu-1):
            k = (i+1) % nu; fs.append((j*nu+i, j*nu+k, (j+1)*nu+k, (j+1)*nu+i)); ix.append(col(i, j) if col else 0)
    return mesh(vs, fs, c, ix if col else None, thick)
def soft(pts, closed=False, step=.035):
    "A line of (x, y[, how round]) with its corners rounded, in small steps."
    n = len(pts); out = []
    for i in range(n):
        p = V(pts[i][:2]); r = pts[i][2] if len(pts[i]) > 2 else 0
        if r and (closed or 0 < i < n-1):
            a, b = V(pts[i-1][:2])-p, V(pts[(i+1) % n][:2])-p; ra, rb = min(r, a.length*.499), min(r, b.length*.499)
            s, e = p+a.normalized()*ra, p+b.normalized()*rb
            for k in range(11): t = k/10; out.append(s*(1-t)**2 + p*2*t*(1-t) + e*t*t)
        else: out.append(p)
    if closed: out.append(out[0])
    full = [out[0]]
    for q in out[1:]:
        a = full[-1]; m = max(1, int((q-a).length/step))
        for k in range(1, m+1): full.append(a+(q-a)*k/m)
    return full[:-1] if closed else full
def lathe(pts, c, n=160, rib=None, twist=0, stripes=None, warp=None, closed=False):
    "Turned on a wheel. pts go (radius, height[, how round]). rib(a, r, z) scales the radius. stripes: colors one after another round it."
    pr = soft(pts, closed); pr = pr+[pr[0]] if closed else pr
    def f(i, j):
        r, z = pr[j]; a = 2*math.pi*i/n + twist*z
        if rib: r *= rib(a, r, z)
        q = (r*math.sin(a), -r*math.cos(a), z); return warp(*q) if warp else q
    return grid(f, n, len(pr), c, True, (lambda i, j: stripes(i/n)) if stripes else None)
def dome(r, z0, z1, k=2.0, edge=0):
    "Side of a cap from its rim up to its top, for lathe. k above 2 is boxier."
    return [(r*max(0, math.cos(t))**(2/k), z0+(z1-z0)*math.sin(t)**(2/k)) for t in [math.pi/2*i/36 for i in range(37)]]
def smoothpath(pts, m=14, closed=False):
    "Points in between, so the line runs smoothly through all of them. Any number of values each."
    n = len(pts); out = []; g = lambda i: pts[i % n] if closed else pts[max(0, min(n-1, i))]
    for i in range(n if closed else n-1):
        a, b, c, d = g(i-1), g(i), g(i+1), g(i+2)
        for k in range(m):
            t = k/m; out.append([.5*(2*q+(r-p)*t+(2*p-5*q+4*r-s)*t*t+(3*q-p-3*r+s)*t**3) for p, q, r, s in zip(a, b, c, d)])
    return out if closed else out+[list(pts[-1])]
def sweep(pts, c, n=36, rib=None, col=None, flat=1, closed=False, m=14, up=(0,0,1)):
    "A soft rope through points (x, y, z, radius). rib(a, t) scales the radius. flat squeezes it along up."
    q = smoothpath(pts, m, closed); L = len(q); ps = [V(p[:3]) for p in q]; rs = [p[3] for p in q]; rows = []
    for i in range(L):
        t = ((ps[(i+1) % L]-ps[i-1]) if closed else (ps[min(L-1, i+1)]-ps[max(0, i-1)])).normalized(); s = t.cross(V(up)); s = s.normalized() if s.length > 1e-4 else V((1,0,0)); rows.append((ps[i], t, s, s.cross(t), rs[i], i/(L-1)))
    if not closed: # round ends
        a, z = rows[0], rows[-1]; K = 7
        rows = [(a[0]-a[1]*a[4]*math.cos(k*math.pi/2/K), *a[1:4], max(1e-4, a[4]*math.sin(k*math.pi/2/K)), 0) for k in range(K)] + rows + [(z[0]+z[1]*z[4]*math.sin(k*math.pi/2/K), *z[1:4], max(1e-4, z[4]*math.cos(k*math.pi/2/K)), 1) for k in range(1, K+1)]
    if closed: rows.append((*rows[0][:5], 1))
    def f(i, j):
        p, t, s, u, r, w = rows[j]; a = 2*math.pi*i/n; r = r*(rib(a, w) if rib else 1); return p+s*r*math.cos(a)+u*r*flat*math.sin(a)
    return grid(f, n, len(rows), c, True, (lambda i, j: col(i/n, rows[j][5])) if col else None)
def pillow(line, d, c, place=None, p=5, back=1, warp=None):
    "A flat shape with soft edges from its outline. place(u, w, out) says where a point goes; without it the shape stands facing you."
    place = place or (lambda u, w, o: (u, -o, w)); n = len(line); cx, cy = sum(q[0] for q in line)/n, sum(q[1] for q in line)/n
    ro = [math.sin(math.pi/2*k/14) for k in range(15)]; rings = [(r, 1) for r in ro]+[(r, -back) for r in reversed(ro[:-1])]
    def f(i, j):
        r, s = rings[j]; u, w = cx+(line[i][0]-cx)*r, cy+(line[i][1]-cy)*r; o = d*s*max(0, 1-r**p)**.5
        return place(*(warp(u, w, o) if warp else (u, w, o)))
    return grid(f, n, len(rings), c, True)
def plate(line, a, b, d, c, x=0, y=0, p=4):
    "Like pillow, with an oval hole (a, b) at (x, y)."
    n = len(line); L = len(q := [math.pi*k/24 for k in range(49)])
    def f(i, j):
        t = q[j]; k = (1-math.copysign(abs(math.cos(t))**(2/p), math.cos(t)))/2; o = d*math.copysign(abs(math.sin(t))**(2/p), 1); g = math.atan2((line[i][0]-x)/a, (line[i][1]-y)/b); h = V((x+a*math.sin(g), y+b*math.cos(g))); e = h.lerp(V(line[i]), k); return (e.x, -o, e.y)
    front = grid(f, n, 25, c, True); return grid(lambda i, j: (lambda v: (v[0], .3*d, v[2]))(f(i, j)), n, 25, c, True), front
def star(R, r, n=5, soften=.06, turn=0):
    return soft([((R if k % 2 == 0 else r)*math.sin(turn+k*math.pi/n), (R if k % 2 == 0 else r)*math.cos(turn+k*math.pi/n), soften) for k in range(2*n)], True, .02)
def oval(a, b, p=2, n=72):
    g = lambda v: math.copysign(abs(v)**(2/p), v); return [(a*g(math.sin(2*math.pi*k/n)), b*g(math.cos(2*math.pi*k/n))) for k in range(n)]
def petal(l, w, tip=.6, n=48):
    "A leaf or feather from (0,0) up to l, widest at tip."
    out = []
    for k in range(n):
        t = 2*math.pi*k/n; y = (1-math.cos(t))/2; s = y**(math.log(.5)/math.log(tip)); out.append((w*math.copysign(max(0, math.sin(math.pi*s))**.62, math.sin(t)), l*y))
    return out
def frame(D, up=(0,0,1)):
    D = V(D).normalized(); r = V(up).cross(D); r = r.normalized() if r.length > .05 else V((1,0,0)); return D, r, D.cross(r)
def at(D, R=1, spin=0, flat=True, up=(0,0,1), org=(0,0,0)):
    "A place for pillow: on the ball in direction D. flat=False bends the shape round the ball."
    D, r, u = frame(D, up); cs, sn = math.cos(spin), math.sin(spin); org = V(org)
    def f(a, b, o):
        a, b = a*cs+b*sn, b*cs-a*sn
        return org+D*(R+o)+r*a+u*b if flat else org+(D*R+r*a+u*b).normalized()*(R+o)
    return f
def face(x, z): return V((x, -math.sqrt(max(0, 1-x*x-z*z)), z))
def ribbon(pts, w, d, c, R=1.0, col=None, n=9, m=18, taper=None, wave=None):
    "A strap lying on the ball through directions pts."
    q = [V(p).normalized() for p in smoothpath(pts, m)]; L = len(q); e = [(-1, 0)]+[(-1+2*k/(n-1), 1) for k in range(n)]+[(1, 0)]
    def f(i, j):
        t = (q[min(L-1, j+1)]-q[max(0, j-1)]).normalized(); s = t.cross(q[j]); a, o = e[i]; k = w*(taper(j/(L-1)) if taper else 1); o = o*d*(1-.35*abs(a)**4)
        return (q[j]+s*a*k).normalized()*(R+o+(wave(a, j/(L-1)) if wave else 0))
    return grid(f, len(e), L, c, False, (lambda i, j: col((i-1)/(n-1), j/(L-1))) if col else None)
def ball(r, x=0, y=0, z=0, c="snow", s=(1,1,1), n=48):
    return lathe([(r*math.sin(math.pi*k/28), -r*math.cos(math.pi*k/28)) for k in range(29)], c, n, warp=lambda a, b, d: (x+a*s[0], y+b*s[1], z+d*s[2]))
def donut(R, r, x=0, y=0, z=0, c="snow", k=1.0, axis="z", n=160, rib=None, col=None):
    f = lambda i, j: (lambda a, b: (lambda rr, h: (x+rr*math.sin(a), y-rr*math.cos(a), z+h) if axis == "z" else (x+rr*math.sin(a), y-h, z+rr*math.cos(a)))(R+r*(rib(a, b) if rib else 1)*math.cos(b), r*(rib(a, b) if rib else 1)*k*math.sin(b)))(2*math.pi*i/n, 2*math.pi*j/90)
    return grid(f, n, 91, c, True, (lambda i, j: col(i/n)) if col else None)
def brick(w, d, h, x=0, y=0, z=0, c="snow", b=.05):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z)); o = bpy.context.object; o.scale = (w, d, h); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); o.data.materials.append(mat(c))
    m = o.modifiers.new("b", "BEVEL"); m.width = min(b, w/2.05, d/2.05, h/2.05); m.segments = 8
    for p in o.data.polygons: p.use_smooth = True
    m = o.modifiers.new("w", "WEIGHTED_NORMAL"); return o
def rope(pts, r, c, **k): return sweep([(*p, r) for p in pts], c, **k)
def moved(f, loc=(0,0,0), roll=0, pitch=0, yaw=0, s=1):
    "Runs f, then moves what it made: turned first, then tipped towards you (pitch), then to the right (roll). Degrees."
    was = set(bpy.data.objects); f(); r = math.radians
    M = Matrix.Translation(loc) @ Matrix.Rotation(r(roll), 4, "Y") @ Matrix.Rotation(r(pitch), 4, "X") @ Matrix.Rotation(r(yaw), 4, "Z") @ Matrix.Diagonal((*(V((s,)*3) if isinstance(s, (int, float)) else V(s)), 1))
    bpy.context.view_layer.update()
    for o in [o for o in bpy.data.objects if o not in was and not o.parent]: o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()
def merged(f, c, voxel=.014, smooth=10):
    "Runs f and melts everything it made into one soft piece."
    was = set(bpy.data.objects); f(); bpy.context.view_layer.update(); new = [o for o in bpy.data.objects if o not in was]; dg = bpy.context.evaluated_depsgraph_get(); vs, fs = [], []
    for o in new:
        e = o.evaluated_get(dg); me = e.to_mesh(); k = len(vs); vs += [o.matrix_world @ v.co for v in me.vertices]; fs += [tuple(k+i for i in p.vertices) for p in me.polygons]; e.to_mesh_clear()
    for o in new: bpy.data.objects.remove(o, do_unlink=True)
    o = mesh(vs, fs, c); m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel; m.use_smooth_shade = True
    m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = smooth; return o
def worn(f, roll=0, pitch=0, yaw=0, shift=(0,0,0), hide=True):
    "On Pip: he hides what is behind him but isn't drawn. Things for his back are drawn whole."
    if hide: dot().is_holdout = True
    moved(f, V((0,0,PZ))+V(shift), roll, pitch, yaw)
def beside(f, x=1.0, y=-1.0, yaw=0, s=1, floor=-.885, roll=0):
    "Next to Pip on his floor. f makes it standing on 0."
    dot().is_holdout = True; moved(f, V((x, y, PZ+floor)), roll, 0, yaw, s)

# ---- on the head
def flower():
    def make():
        D = V((.52, -.60, .66))
        for k in (1.75, 3.0): pillow(petal(.56, .15, .55), .05, "leaf", at(D, .98, k), 3, warp=lambda u, w, o: (u, w, o-.25*w*w))
        for k in range(6): pillow(petal(.49, .175, .66), .065, "petal", at(D, 1.03, k*math.pi/3+.2), 2.2, warp=lambda u, w, o, k=k: (u, w, o+.04*(k % 2)+.25*w*w-.7*u*u))
        a = at(D, 1.03); pillow(oval(.165, .165), .12, "marigold", lambda u, w, o: a(u, w, o+.055), 2)
    worn(make, roll=-3)
def party():
    def make():
        lathe([(.64,.70), (.60,.80), (.03,1.60,.03), (0,1.605)], ["royal","snow"], 160, lambda a, r, z: 1+.05*math.sin(math.pi*max(0, min(1, (z-.75)/.9))), 2.4, lambda t: int(t*10) % 2)
        for k in range(20): a = 2*math.pi*k/20; ball(.088, .635*math.sin(a), -.635*math.cos(a), .775, "sun")
        pom(0, 0, 1.565, .15, "sun")
    worn(make, 11, 2)
def pom(x, y, z, r, c, n=90):
    ball(r*.72, x, y, z, c); g = math.pi*(3-5**.5)
    for k in range(n): h = 1-2*(k+.5)/n; q = math.sqrt(1-h*h); ball(r*.27, x+r*.76*q*math.cos(g*k), y+r*.76*q*math.sin(g*k), z+r*.76*h, c, n=16)
def beanie():
    def make():
        lathe([(.90,.40)]+dome(.985,.42,1.30,2.15), "marigold", 240, lambda a, r, z: 1+.022*min(1, r/.5)*math.cos(30*a))
        lathe([(.92,.34,.07),(1.075,.34,.08),(1.075,.66,.08),(.92,.66,.07)], "cream", 288, lambda a, r, z: 1+.022*math.cos(36*a), closed=True)
        pom(0, 0, 1.40, .235, "cream", 130)
    worn(make, 7, -2)
def propeller():
    def make():
        lathe(dome(.93,.46,1.14,2.1), ["cherry","sun","royal","mint"], 160, lambda a, r, z: 1-.02*min(1, r/.3)*abs(math.cos(4*a+math.pi/2*0))**24, 0, lambda t: int(t*8+.0) % 4)
        donut(.905, .05, z=.47, c="royal", k=1.1); lathe([(0,1.10),(.10,1.12),(.10,1.19,.05),(0,1.19)], "sun", 64); rope([(0,0,1.15),(0,0,1.36)], .032, "snow")
        def blades():
            for s in (0, math.pi):
                D = V((0,0,1)); t = math.radians(38)
                pillow(petal(.66, .19, .66), .04, "cherry" if s else "sun", lambda u, w, o, s=s: (lambda x, y, z: (x*math.cos(s)-y*math.sin(s), x*math.sin(s)+y*math.cos(s), z))(w, u*math.cos(t)-o*math.sin(t), u*math.sin(t)+o*math.cos(t)), 4)
            ball(.075, 0, 0, .02, "royal", (1,1,.8))
        moved(blades, (0,0,1.39), 0, 16, -20)
    worn(make, 8)
def catears():
    def make():
        for s in (-1, 1):
            def ear():
                line = soft([(-.40,-.22,.10),(-.05,.62,.34),(.40,-.22,.10)], True, .02); cup = lambda u, w, o: (u, w, o-.30*u*u)
                pillow(line, .135, "smoke", None, 2.6, warp=cup)
                pillow([(u*.56, .165+w*.52) for u, w in line], .07, "rose", None, 2.4, warp=lambda u, w, o: cup(u, w, o+.092))
            moved(lambda: moved(ear, s=(s,1,1)), V((s*.52, -.20, .80)), s*27, 4, s*8)
        rope([(1.0*math.sin(math.radians(a)), -.20, 1.0*math.cos(math.radians(a))) for a in range(-72, 73, 8)], .036, "smoke") # the band they sit on
    worn(make, 3)
def straw():
    def make():
        w = lambda x, y, z: (x, y, z+(lambda r: .10*max(0, r-.72)*math.cos(2*math.atan2(y, x)))(math.hypot(x, y)))
        rip = lambda a, r, z: 1
        pr = soft([(0,1.24),(.62,1.24,.16),(.74,.68,.10),(1.20,.60,.05),(1.20,.55,.03),(.70,.60)], step=.008)
        def bump(j): r, z = pr[j]; return .0075*math.cos(2*math.pi*(r-z)/.052)
        grid(lambda i, j: (lambda r, z, a: w(r*math.sin(a), -r*math.cos(a), z+bump(j)))(pr[j][0], pr[j][1], 2*math.pi*i/160), 160, len(pr), "straw", True)
        lathe([(.735,.72),(.752,.72,.015),(.722,.90,.015),(.70,.90)], "royal", warp=w)
    worn(make, 9, -3)
def cowboy():
    def make():
        def w(x, y, z):
            r = math.hypot(x, y); k = max(0, r-.70)
            if k > 0: return (x*(1-.10*k), y, z+.95*k**1.35*(x/r)**2-.28*k*(y/r)**2)
            h = max(0, min(1, (z-.80)/.6)); pinch = 1-.30*h*max(0, -y/.6)**1.5
            return (x*pinch, y*.96, z-.20*h*math.exp(-(x/.17)**2)*(1 if r < .62 else .6))
        lathe([(0,1.46),(.44,1.48,.22),(.66,.74,.10),(1.27,.72,.05),(1.27,.67,.03),(.60,.68)], "caramel", 200, warp=w)
        lathe([(.655,.76),(.685,.76,.015),(.655,.90,.015),(.62,.90)], "cocoa", 200, warp=lambda x, y, z: (x, y*.97, z))
        pillow(star(.13,.06,5,.02), .03, "gold", at((0,-1,.0), .675, org=(0,0,.86)), 4)
    worn(make, 8, 1)
def grad():
    def make():
        lathe([(.80,.53),(.845,.55,.03),(.74,1.03,.06),(0,1.04)], "indigo")
        def board():
            brick(1.42, 1.42, .075, 0, 0, 0, "indigo", .035); ball(.075, 0, 0, .06, "sun", (1,1,.7))
        moved(board, (0,0,1.09), 0, 0, 38)
        pts = [(0,0,1.18),(.3,-.20,1.17),(.62,-.40,1.17),(.77,-.50,1.10),(.80,-.52,.88),(.80,-.52,.74)]; rope(pts, .03, "sun")
        moved(lambda: (ball(.06, 0, 0, .0, "sun"), lathe([(.045,-.02),(.065,-.05,.02),(.10,-.32,.02),(0,-.32)], "sun", 120, lambda a, r, z: 1+.10*math.cos(12*a))), (.80,-.52,.72))
    worn(make, 7, 11)
def frog():
    def make():
        def body():
            lathe([(0,.40),(.95,.40)]+dome(.995,.44,1.17,2.1), "frog")
            for s in (-1, 1): ball(.285, s*.50, -.18, 1.08, "frog")
        merged(body, "frog", .018, 14)
        donut(.955, .062, z=.44, c="frogl", k=1.1)
        for s in (-1, 1):
            D = V((s*.10, -1, .16)); o = V((s*.50, -.18, 1.09)); pillow(oval(.215,.215), .09, "snow", at(D, .245, org=o), 2.4); pillow(oval(.115,.135), .05, "ink", at(D+V((-s*.05,0,.02)), .325, org=o), 2.2); ball(.034, *(o+(D+V((.12,0,.16))).normalized()*.385), "snow")
    worn(make, 5, 0)
def viking():
    def make():
        lathe(dome(.975,.40,1.17,2.1), "steel"); lathe([(.90,.36,.03),(1.02,.36,.04),(1.01,.60,.04),(.90,.60,.03)], "gold", closed=True)
        ribbon([(0,-1,.45),(0,-.8,.85),(0,-.25,1.12),(0,.4,1.0)], .09, .035, "gold", 1.0, wave=lambda a, t: .16*math.sin(math.pi*min(1, t*1.15))+.02)
        for k in range(14): a = 2*math.pi*(k+.5)/14; ball(.042, 1.02*math.sin(a), -1.02*math.cos(a), .48, "cream", (1,1,1))
        for s in (-1, 1):
            sweep([(s*.80,-.05,.74,.19),(s*1.02,-.08,.86,.175),(s*1.15,-.10,1.10,.135),(s*1.13,-.10,1.36,.08),(s*1.03,-.09,1.55,.025)], "horn", up=(0,1,0)); 
            moved(lambda: donut(.185,.05, c="gold", k=1.3, n=64), (s*.93,-.065,.795), s*62)
    worn(make, 5)
def moon(R, n=40):
    "A crescent, as an outline round its own middle."
    a = [(R*math.sin(t), R*math.cos(t)) for t in [math.radians(20+320*k/n) for k in range(n+1)]]; return a
def wizard():
    def make():
        lathe([(.60,.70),(.70,.76,.05),(1.24,.62,.05),(1.24,.57,.03),(.6,.62)], "indigo", warp=lambda x, y, z: (x, y, z+(lambda r, a: .20*max(0, r-.7)*math.cos(2*a+.5)+.05*max(0, r-.7)*math.sin(5*a))(math.hypot(x, y), math.atan2(y, x))))
        path = [(0,0,.70,.735),(0,0,.86,.62),(.01,0,1.06,.46),(.07,-.01,1.27,.315),(.21,-.03,1.46,.20),(.40,-.06,1.55,.115),(.56,-.08,1.50,.045)]
        sweep(path, "indigo", 96, lambda a, t: 1+.035*math.sin(26*t+1.5*math.sin(a))*min(1, t*3), up=(0,1,0))
        lathe([(.70,.755),(.725,.755,.02),(.64,.885,.02),(.60,.885)], "sun")
        for x, z, r, s in ((-.20,1.06,.13,.2),(.22,1.02,.085,-.3),(.06,1.28,.075,.1),(-.40,.96,.06,0)):
            R = (.62+(z-.86)*(-.78)); cx = .06*max(0, z-1.0)*3; dx = x-cx; y = -math.sqrt(max(.01, R*R-dx*dx)); pillow(star(r, r*.5, 5, r*.25, s), .03, "sun", at((dx, y, .55*R), 0, org=(x, y*1.0, z)), 4)
    worn(make, 6, 1)
def tophat():
    def make():
        lathe([(.60,.72),(.64,.80,.08),(1.04,.74,.05),(1.04,.69,.03),(.60,.68)], "aubergine", warp=lambda x, y, z: (x, y, z+(lambda r: 1.1*max(0, r-.72)**1.4*(x/max(r, .01))**2-.12*max(0, r-.72)*(y/max(r, .01))**2)(math.hypot(x, y))))
        lathe([(.655,.74),(.60,1.02,.3),(.72,1.62,.05),(0,1.62)], "aubergine")
        lathe([(.655,.775),(.672,.775,.015),(.636,.985,.015),(.60,.985)], "rose")
    worn(make, 9, -6)
def halo():
    def make(): donut(.56, .088, z=0, c="haloglow")
    worn(lambda: moved(make, (0,0,1.38), 0, 15), 7)
def crown():
    def make():
        n = 5; N = 240
        def top(a): t = abs(((a*n/(2*math.pi)) % 1)-.5)*2; return .98+.40*t**1.25
        pr = [(0,0),(0,1),(.5,1),(1,1),(1,0)]
        def f(i, j):
            a = 2*math.pi*i/N; h = top(a); k = j/40
            if k <= .45: u = k/.45; z = .62+(h-.62)*u; r = .80+.10*(z-.62)
            elif k <= .55: t = (k-.45)/.1*math.pi; r = .80+.10*(h-.62)-.035+.035*math.cos(t); z = h+.035*math.sin(t)
            else: u = 1-(k-.55)/.45; z = .62+(h-.62)*u; r = .73+.10*(z-.62)
            return (r*math.sin(a), -r*math.cos(a), z)
        grid(f, N, 41, "gold", True)
        donut(.80,.05,z=.63,c="gold"); donut(.83,.035,z=.90,c="gold")
        for k in range(n):
            a = 2*math.pi*k/n; ball(.075, .885*math.sin(a), -.885*math.cos(a), 1.44, "pearl"); D = V((math.sin(a), -math.cos(a), 0)); pillow(oval(.075,.085), .06, "ruby" if k == 0 else "royal", at(D, .81, org=(0,0,.765)), 2.2)
            b = a+math.pi/n; ball(.034, .825*math.sin(b), -.825*math.cos(b), .765, "pearl")
    worn(make, 8, 1)

# ---- on the face
EZ = -.05 # the middle of the eyes, on the ball's front
def lensframe(s, line, r, c, lens, y=-1.02, x=.30, turn=11, tint=True):
    def make():
        rope([(u, 0, w) for u, w in line], r, c, closed=True, m=2, n=24, up=(0,1,0)); 
        if lens: pillow(line, .012, lens, None, 8)
    moved(make, (s*x, y, EZ), 0, 0, s*turn)
def glasses():
    def make():
        for s in (-1, 1):
            lensframe(s, oval(.25,.275,2.3,40), .05, "tort", "lens", x=.312)
            rope([(s*.56,-.965,.03),(s*.63,-.87,.045),(s*.69,-.76,.05)], .042, "tort")
            moved(lambda: pillow(oval(.022,.085), .006, "glint"), (s*.312-.115, -1.05, EZ+.10), 32)
        rope([(-.075,-1.06,EZ+.08),(0,-1.09,EZ+.125),(.075,-1.06,EZ+.08)], .042, "tort")
    worn(make)
def stars():
    "Two upright stars, an eye in the middle of each. The points that meet over the nose are the bridge."
    def make():
        for s in (-1, 1): lensframe(s, [(u*.78, w) for u, w in star(.50,.30,5,.10,s*math.radians(4))], .055, "starrim", "starlens", x=.327, turn=5)
        for s in (-1, 1): lensframe(s, [(u*.78, w) for u, w in star(.50,.30,5,.10,s*math.radians(4))], .073, "starline", None, y=-.985, x=.327, turn=5) # a darker line on both sides, for a gold or a butter Pip
        rope([(-.07,-1.055,EZ+.135),(0,-1.07,EZ+.145),(.07,-1.055,EZ+.135)], .054, "starrim")
    worn(make)
def patch():
    def make():
        D = face(.27, -.05); line = soft([(-.31,.33,.16),(.32,.33,.16),(.29,-.12,.26),(0,-.42,.22),(-.28,-.12,.26)], True, .02)
        pillow(line, .075, "ink", at(D, 1.01, 0, False), 3.2)
        a = at(D, 1.01, 0, False); L = len(line)
        q = [(u*.86, (w+.02)*.86-.0) for u, w in line]; per = [0]
        for k in range(L): per.append(per[-1]+(V(q[(k+1) % L])-V(q[k])).length)
        n = 22
        def pt(d):
            d %= per[-1]; k = max(i for i in range(L) if per[i] <= d); t = (d-per[k])/(per[k+1]-per[k]); return V(q[k]).lerp(V(q[(k+1) % L]), t)
        for k in range(n): u = [pt((k+t)*per[-1]/n) for t in (.22,.5,.72)]; rope([a(x, y, .055) for x, y in u], .0125, "cream", m=3, n=10)
        ribbon([face(.12,.18), face(-.18,.42), face(-.50,.60), V((-.80,-.10,.62)), V((-.80,.3,.5))], .062, .035, "ink", 1.0)
        ribbon([face(.50,.06), face(.72,-.10), face(.90,-.22), V((.97,.1,-.28))], .062, .035, "ink", 1.0)
    worn(make)

# ---- round the neck
def bow():
    def make():
        for s in (-1, 1):
            def f(i, j):
                u = j/40; b = 2*math.pi*i/72; e = 1 if u < .84 else math.sqrt(max(0, 1-((u-.84)/.16)**2)); H = (.115+.17*u**.8)*(.35+.65*e if u > .84 else 1); T = (.075+.075*math.sin(math.pi*min(1, u*.95)))*e
                g = lambda v, p: math.copysign(abs(v)**p, v); w = math.sin(b); fold = 1-.30*(1-u)*math.cos(3.2*math.pi*w)*(abs(w) < .95)
                return (s*(.06+.50*u+.05*abs(w)**2*u), -T*g(math.cos(b), .75)*fold, H*g(w, .8))
            grid(f, 72, 41, "deep", True)
            for u, w in ((.36,.10),(.36,-.11),(.58,0),(.80,.15),(.80,-.15)):
                i = 72*math.asin(w/(.115+.17*u**.8)/1.0)/(2*math.pi) if abs(w) < .28 else 0; p = f(i, u*40); pillow(oval(.038,.038), .016, "snow", at((s*.15*(u-.4), -1, w*.8), 0, org=p), 2.5)
        ball(.115, 0, -.05, 0, "deep", (.85,.95,1.12))
    worn(lambda: moved(make, (0,-.93,-.60), -5, 6))
def scarf():
    def make():
        def wrap(z0, back, side, r, turn, stripes):
            pts = []
            for k in range(24): a = 2*math.pi*k/24; z = z0+back*(1-math.cos(a))/2+side*math.sin(a); h = math.sqrt(1-z*z); pts.append((*(V((h*math.sin(a), -h*math.cos(a), z))*(1+r*.52)), r))
            sweep(pts, ["teal","cream"], 120, lambda a, t: 1+.05*math.cos(4*a+turn*2*math.pi*t)+.012*math.cos(20*a), lambda a, t: 1 if stripes and (.26 < (t*8+.1) % 1 < .40 or .56 < (t*8+.1) % 1 < .70) else 0, 1.12, True, 12)
        wrap(-.70, .34, .02, .150, 2, True); wrap(-.455, .30, .055, .150, -2, True)
        def tail(p, l, w, turn, yaw):
            def f(i, j):
                b = 2*math.pi*i/96; u = j/60; e = math.sqrt(max(0, 1-((u-.95)/.05)**2)) if u > .95 else 1; g = lambda v: math.copysign(abs(v)**.55, v)
                return (w*g(math.sin(b))*(.72+.28*min(1, u*2)), -(.062*(1+.16*math.cos(5*math.pi*g(math.sin(b))))*g(math.cos(b))*e+.05*math.sin(math.pi*u)), -l*u)
            def one():
                grid(f, 96, 61, ["teal","cream"], True, lambda i, j: 1 if 30 <= j < 37 or 43 <= j < 50 else 0)
                for k in range(4): x = w*(-.74+.493*k); sweep([(x,0,-l+.02,.046),(x*1.03,0,-l-.03,.050),(x*1.05,0,-l-.05,.040)], "cream", n=14, up=(0,1,0))
            moved(one, p, turn, 0, yaw)
        tail((-.88,-.70,-.40), .38, .16, 20, -40); tail((-.66,-.96,-.38), .42, .185, 4, -26)
        sweep([(-.64,-.76,-.25,.10),(-.72,-.93,-.31,.135),(-.74,-1.0,-.44,.145),(-.70,-.95,-.57,.135),(-.62,-.78,-.65,.10)], "teal", 120, lambda a, t: 1+.035*math.cos(6*a), up=(1,0,0))
    worn(make)
def bandana():
    def make():
        def at_(u, v):
            W = .93*(1-v)**.85+.0; x = u*W; z = (-.36-.13*(1-u*u))*(1-v)+(-.88)*v; r = math.hypot(x, max(z, -.62)); y = -math.sqrt(max(.03, 1-min(.97, r*r)))
            n = V((x, y, max(z, -.62)*.6)).normalized(); fold = .022*math.cos(9*u+2*v)*(1-v)*(1-u*u)
            return V((x, y, z))+n*(.045+fold+.03*v)
        N = 81; M = 45
        grid(lambda i, j: at_(-1+2*i/(N-1), min(.985, j/(M-1))), N, M, "marigold", thick=.035)
        e = [at_(-1, t/14*.985)+V((0,-.015,0)) for t in range(15)]+[at_(1, .985-t/14*.985)+V((0,-.015,0)) for t in range(15)]
        rope([tuple(p) for p in e], .022, "snow", m=3, n=12)
        sweep([(*(at_(-1+2*k/12, 0)+V((0,.0,.005))), .062) for k in range(13)], "marigold", rib=lambda a, t: 1+.08*math.cos(3*a+30*t))
        for v, us in ((.16, (-.72,-.36,0,.36,.72)), (.38, (-.55,0,.55)), (.60, (-.42,.42)), (.27,(-.86,.86)), (.76,(0,))):
            for u in us: p = at_(u, v); n = V((p.x, p.y, p.z*.5)).normalized(); pillow(oval(.036,.036), .014, "snow", at(n, .018, org=p), 2.5)
        for a, b in (((-.95,-.30,-.33),(-1.10,-.32,-.50)),((-.95,-.30,-.33),(-1.17,-.30,-.30))): sweep([(*a,.035),(*(V(a).lerp(V(b), .5)),.065),(*b,.05)], "marigold", flat=.6, up=(0,1,0))
        ball(.085, -.94, -.32, -.34, "marigold")
    worn(make)
def medal():
    def make():
        for s in (-1, 1): ribbon([V((s*.97,.1,-.18)), face(s*.80,-.27), face(s*.45,-.44), face(s*.02,-.60)], .10, .03, ["deep","snow","deep"], 1.0+.012*(s > 0), lambda a, t: 1 if .36 < a < .64 else 0, n=12)
        def disc():
            lathe([(0,-.035),(.27,-.035,.02),(.29,.02,.03),(.22,.045,.02),(.215,.028,.01),(0,.03)], "gold", 96); pillow(star(.16,.08,5,.035), .03, "sun", lambda u, w, o: (u, w, .03+o), 4); donut(.255,.024,z=.03,c="gold",n=96)
        moved(disc, (0,-1.0,-.625), 0, 90)
        moved(lambda: donut(.05,.016, c="gold", axis="y", n=40), (0,-.95,-.355))
    worn(make)
def pearls():
    def make():
        n = 25
        for k in range(n):
            a = 2*math.pi*k/n; f = math.cos(a); D = V((math.sin(a)*.86, -f*.86, -.46-.20*max(0, f)**1.0)).normalized(); r = .092+.038*max(0, f); ball(r, *(D*(1+r*.55)), "pearl")
    worn(make)

# ---- on the back: drawn whole, and the ball goes on top
def cape():
    "The cloth behind him. cape_front is what goes round his neck: a cape is two pictures, one behind the ball and one on it."
    def make():
        def f(i, j):
            u = -1+2*i/240; v = j/70; e = abs(u); top = .15+.14*(1-u*u); low = -.905+.034*math.cos(14*u+.4)+.13*e**9
            return (u*(1.0+.335*v**1.15)+.012*v*math.sin(14*u), .25+.12*v**.7*math.cos(14*u+.4)-.10*u*u, top+(low-top)*v)
        grid(f, 241, 71, "royal", thick=.06)
        rope([tuple(f(i, 70)) for i in range(0, 241, 5)], .040, "sun", m=4, n=16)
    worn(make, hide=False)
def cape_front():
    def make():
        for s in (-1, 1):
            q = [V((s*.90,.44,.10)), V((s*.998,.06,-.01)), face(s*.90,-.17), face(s*.60,-.385), face(s*.28,-.51), face(s*.0,-.565)]
            ribbon(q, .165, .055, "royal", 1.0, n=21, taper=lambda t: 1-.66*t**1.1, wave=lambda a, t: .012*math.cos(2.5*math.pi*a))
        D = face(0,-.57); a = at(D, 1.07); pillow(oval(.135,.135), .05, "gold", a, 4); pillow(star(.088,.045,5,.02), .022, "snow", lambda u, w, o: a(u, w, o+.045), 4)
    worn(make)
def wings():
    def make():
        for s in (-1, 1):
            def wing():
                rows = [("feather3", 9, .99, .125, 73, -50, .10), ("feather2", 8, .73, .125, 69, -54, .02), ("feather", 7, .48, .125, 64, -58, -.05)]
                for c, n, l, w, a, b, y in rows:
                    for k in range(n):
                        t = k/(n-1); deg = a+(b-a)*t; L = l*(1-.42*t); g = math.radians(90-deg)
                        pillow(petal(L, w, .74), .045, c, at((0,-1,0), 0, g, org=(0, y-.012*k, 0)), 3)
                ball(.20, .02, -.07, .05, "feather", (1,.5,1.2))
            moved(wing, (s*.56, .2, .10), 0, 0, 0, (s,1,1))
    worn(make, hide=False)
def backpack():
    "The bag, looking out over one shoulder. backpack_front is the two straps on the ball."
    def make():
        def bag():
            brick(1.72, .55, 1.62, 0, 0, 0, "teal", .27); brick(1.80, .62, .66, 0, 0, .50, "marigold", .27)
            rope([(-.16,-.05,.80),(-.15,-.05,.92),(0,-.05,.965),(.15,-.05,.92),(.16,-.05,.80)], .042, "leather")
            for s in (-1, 1):
                lathe([(0,-.34),(.17,-.34,.10),(.19,.12,.03),(0,.12)], "marigold", 80, warp=lambda x, y, z: (s*.93+x, y, z-.22)); lathe([(.14,.02),(.215,.02,.02),(.205,.15,.05),(0,.17)], "leather", 80, warp=lambda x, y, z: (s*.93+x, y, z-.22))
        moved(bag, (.15,.45,.07), 9)
    worn(make, hide=False)
def backpack_front():
    def make():
        for s in (-1, 1):
            up = [V((s*.46,.30,.84)), V((s*.52,-.08,.85)), face(s*.62,.52), face(s*.725,.20), face(s*.765,-.12)]; low = [face(s*.765,-.10), face(s*.77,-.34), V((s*.78,-.10,-.62)), V((s*.66,.3,-.7))]
            ribbon(low, .052, .03, "smoke"); ribbon(up, .098, .065, "leather", n=15, taper=lambda t: 1 if t < .92 else math.sqrt(max(.02, 1-((t-.92)/.09)**2)))
            for e in (-1, 1): ribbon([V(q)+V((s*.0,0,0))+(V((e*.066,0,0)) if abs(V(q).y) > .05 else V((e*.066,0,0))) for q in up[1:]], .009, .012, "cream", 1.058)
            a = at(face(s*.768,-.17), 1.035, 0); q = [(u, w) for u, w in oval(.085,.062,4,40)]; rope([a(u, w, .02) for u, w in q], .020, "gold", closed=True, m=2, n=14)
    worn(make)
def jetpack():
    def make():
        for s in (-1, 1):
            def tank():
                lathe([(0,.43)]+dome(.245,.44,.90,1.75), "cherry", 96); lathe([(.245,.45),(.25,-.36,.10),(.17,-.46,.05),(0,-.46)], "milk", 96)
                donut(.245,.03,z=.43,c="sun",n=96); donut(.25,.028,z=-.16,c="royal",n=96,k=2.2); lathe([(.10,-.42),(.20,-.62,.03),(.15,-.62,.02),(0,-.55)], "smoke", 96)
                lathe([(0,-.52),(.13,-.62,.1),(.10,-.78,.1),(0,-.96)], "flame", 64); lathe([(0,-.55),(.08,-.63,.06),(.05,-.72,.05),(0,-.82)], "flamel", 64, warp=lambda x, y, z: (x, y-.10, z))
            moved(tank, (s*1.03,.05,.02), s*-3)
        rope([(-1.0,.2,.2),(1.0,.2,.2)], .1, "smoke")
    worn(make, hide=False)

# ---- beside him
def eye(x, y, z, r, look=(-.3,-1,.25)):
    o = V((x,y,z)); ball(r, x, y, z, "ink"); ball(r*.34, *(o+V((look[0]*.2,-1,.75)).normalized()*r*.86), "snow")
def duck():
    def make():
        def body():
            ball(.30, 0, 0, .33, "yolk", (1.18,1,.92)); sweep([(.18,0,.40,.17),(.34,0,.47,.11),(.46,0,.60,.035)], "yolk", up=(0,1,0)); ball(.18, -.12, -.02, .56, "yolk"); ball(.265, -.15, -.03, .77, "yolk", (1.03,1,.96))
        merged(body, "yolk", .013, 9)
        pillow(petal(.36,.13,.55), .06, "sun", at((.12,-1,.0), 0, math.radians(68), org=(-.12,-.30,.33)), 2.5)
        moved(lambda: (ball(.10, 0,-.09,.012,"beak",(1,1.25,.42)), ball(.085, 0,-.075,-.035,"beak",(1,1.1,.35))), (-.15,-.255,.735), 0, 0, -22)
        for x in (-.105,.105): moved(lambda: eye(x*1.05,-.232,.05,.040), (-.15,-.03,.78), 0, 0, -18)
        for x in (-.11,.09): ball(.085, x, -.18, .03, "beak", (1,1.35,.36))
        for a, h in ((-.15,.10),(.12,.12),(.0,.14)): sweep([(-.15,-.03,1.0,.02),(-.15+a*.4,-.03,1.05+h*.4,.018),(-.15+a,-.03,1.0+h,.008)], "yolk", n=12)
    beside(make, .935, -1.0, 0, .92)
def mug():
    def make():
        lathe([(0,0),(.30,0,.07),(.335,.62,.03),(.295,.62,.03),(.27,.50),(0,.50)], "cream"); lathe([(.312,.20),(.330,.20,.01),(.337,.42,.01),(.31,.42)], "teal")
        sweep([(.28,0,.50,.055),(.45,0,.50,.058),(.53,0,.33,.058),(.44,0,.15,.058),(.27,0,.15,.055)], "cream", up=(0,1,0)); lathe([(0,.56),(.30,.56)], "cocoa")
        for x, y, z, r in ((-.13,-.10,.62,20),(.10,-.14,.61,-25),(.02,.08,.66,50),(-.02,-.05,.74,8)): moved(lambda: brick(.17,.17,.15,0,0,0,"snow",.05), (x,y,z), r*.5, 14, r)
    beside(lambda: moved(make, (0,0,0), 0, 0, -12), .825, -1.0, 0, 1.0)
def balloon():
    def make():
        K = [(0,.40)]+[(.40*math.sin(t), .40*math.cos(t)) for t in [math.pi*k/40 for k in range(1, 25)]]
        lathe(K+[(.24,-.355,.2),(.045,-.52,.06),(.02,-.53)], "violet", 128); lathe([(0,-.50),(.03,-.515,.01),(.08,-.59,.02),(0,-.575)], "violet", 48)
    dot().is_holdout = True; moved(make, V((.95,-.62,.735+PZ)), 9, 3)
    moved(lambda: (rope([(.87,-.62,.17),(.85,-.64,.0),(.97,-.68,-.22),(.93,-.74,-.46),(1.0,-.80,-.68)], .0155, "cream", n=12), pillow(star(.17,.095,5,.05,.12), .06, "sun", at((-.1,-1,.1), 0, org=(1.0,-.84,-.77)), 2.6)), (0,0,PZ))
def snail():
    def make():
        merged(lambda: (sweep([(.46,0,.03,.025),(.25,0,.075,.075),(0,0,.095,.10),(-.22,0,.11,.105),(-.36,-.02,.24,.10),(-.40,-.03,.42,.105)], "snailskin", up=(0,1,0)), ball(.125,-.41,-.03,.46,"snailskin")), "snailskin", .011, 6)
        for y, x, z in ((-.09,-.47,.74),(.05,-.36,.76)): rope([(-.41,y*.6-.03,.52),(x*.98,y-.02,.64),(x,y-.03,z)], .022, "snailskin", n=14); eye(x, y-.03, z+.01, .05)
        T = 2.6*2*math.pi; pts = []
        for k in range(73): t = k/72; a = T*t; R = .235*t**.9; pts.append((.08-R*math.cos(a+.7), -.16*(1-t), .40+R*math.sin(a+.7), .045+.075*t))
        sweep(pts, "shell", 28, up=(0,1,0), m=4)
        ball(.26, .08, .03, .40, "shell", (1,.55,1))
    beside(make, .955, -1.0, 0, .88)
def cactus():
    def make():
        lathe([(0,0),(.19,0,.04),(.255,.28,.0),(.295,.28,.03),(.31,.42,.03),(.25,.42,.02),(.24,.37),(0,.37)], "terracotta"); lathe([(0,.385),(.245,.385)], "cocoa")
        r = lambda a, t: 1+.07*math.cos(9*a)
        def green():
            sweep([(0,0,.36,.17),(0,0,.6,.19),(0,0,.95,.165)], "cactus", 108, r, up=(0,1,0))
            sweep([(.12,0,.60,.075),(.28,0,.62,.082),(.35,0,.72,.085),(.35,0,.88,.075)], "cactus", 72, r, up=(0,1,0)); sweep([(-.12,0,.74,.07),(-.25,0,.76,.075),(-.31,0,.84,.075),(-.31,0,.95,.068)], "cactus", 72, r, up=(0,1,0))
        green()
        for k in range(6): pillow(petal(.13,.05,.65), .022, "rose", at((.0,-.35,1), .02, k*math.pi/3, org=(.03,-.02,1.10)), 2.5, warp=lambda u, w, o: (u, w, o+1.6*w*w))
        ball(.036, .03,-.035,1.135,"sun")
        for a in (-60,-20,20,60):
            for k in range(4): t = math.radians(a); z = .52+.15*k+.05*((a//20) % 4 == 1); rr = .185*(1.02 if z < .9 else .93); ball(.014, rr*math.sin(t)*1.04, -rr*math.cos(t)*1.04, z, "cream", n=12)
    beside(make, .95, -1.0, 0, .92, roll=2)
def cat():
    def make():
        merged(lambda: (ball(.25,0,.03,.27,"smoke",(1.05,1,1.1)), ball(.20,0,0,.50,"smoke"), ball(.13,-.17,-.06,.12,"smoke",(1,1.2,1)), ball(.13,.17,-.06,.12,"smoke",(1,1.2,1))), "smoke", .013, 10)
        pillow(oval(.135,.20,2), .07, "snow", at((0,-1,.12), 0, org=(0,-.175,.36)), 2)
        for x in (-.10,.10): ball(.075, x, -.24, .06, "snow", (1,1.3,.8))
        sweep([(.16,.12,.08,.05),(.36,.08,.09,.055),(.46,.02,.24,.055),(.41,0,.42,.052),(.47,-.01,.56,.045)], ["smoke","snow"], up=(0,1,0), col=lambda a, t: 1 if t > .78 else 0)
        def head():
            ball(.255,0,0,0,"smoke",(1.12,.95,.92))
            for s in (-1, 1): moved(lambda: (pillow(soft([(-.12,-.05,.03),(-.01,.21,.05),(.12,-.05,.03)], True, .015), .045, "smoke", None, 3), pillow(soft([(-.07,-.03,.03),(-.01,.13,.04),(.07,-.03,.03)], True, .015), .03, "rose", lambda u, w, o: (u, -.03-o, w), 3)), (s*.165,-.03,.19), s*20)
            for x in (-.055,.055): ball(.078, x, -.20, -.075, "snow", (1,.8,.8))
            ball(.024, 0, -.265, -.035, "rose", (1.3,.8,.9))
            for s in (-1, 1): o = V((s*.115,-.208,.045)); D = V((s*.32,-1,.12)); pillow(oval(.056,.062), .022, "sun", at(D, 0, org=o), 2.2); pillow(oval(.028,.046), .014, "ink", at(D, .018, org=o+V((-.010,0,.004))), 2.2); ball(.011, *(o+V((-.012,-.045,.03))), "snow", n=12)
        moved(head, (-.02,-.05,.73), -7, 0, -10)
    beside(make, .885, -1.0, 0, .98)
def robot():
    def make():
        for s in (-1, 1): brick(.17,.26,.11, s*.13, -.02, .055, "smoke", .05)
        brick(.40,.32,.30, 0, 0, .26, "milk", .10); pillow(oval(.085,.05,3), .02, "sun", lambda u, w, o: (u, -.16-o, .27+w), 4)
        rope([(-.20,0,.31),(-.30,-.03,.24),(-.32,-.08,.17)], .038, "smoke"); rope([(.20,0,.31),(.32,-.02,.36),(.37,-.04,.48)], .038, "smoke"); ball(.06,-.32,-.09,.15,"mint"); ball(.06,.375,-.045,.50,"mint")
        def head():
            brick(.62,.46,.44,0,0,0,"milk",.13); pillow(oval(.245,.155,3.4), .02, "screen", lambda u, w, o: (u, -.228-o, w-.005), 6)
            for x in (-.095,.095): pillow(oval(.034,.062,2.6), .012, "eyeglow", lambda u, w, o: (x+u-.02, -.247-o, w), 3)
            for s in (-1, 1): moved(lambda: lathe([(0,0),(.09,0,.02),(.085,.05,.03),(0,.055)], "mint", 48), (s*.305,0,0), s*90)
            rope([(0,0,.2),(0,0,.33)], .022, "smoke", n=14); ball(.068,0,0,.385,"sun")
        moved(head, (0,-.01,.63), -6)
    beside(make, .95, -1.0, -8, .98)

THINGS = {"wear-"+f.__name__.replace("_", "-"): f for f in (flower, party, beanie, propeller, catears, straw, cowboy, grad, frog, viking, wizard, tophat, halo, crown, glasses, stars, patch,
    bow, scarf, bandana, medal, pearls, cape, cape_front, wings, backpack, backpack_front, jetpack, duck, mug, balloon, snail, cactus, cat, robot)}
