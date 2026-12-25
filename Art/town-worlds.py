"""The twelve monthly worlds of the town. make-town.py loads this file: same command line, camera, light and clay.
Everything stands on z=0 like the rest. Things that float (iceberg, bigduck, paperboat, swan, canoe) have the water at z=0.
A thing that heads somewhere points along +x, and 0 to 3 turn it a quarter left each time, like the cars."""
import random
from mathutils import Matrix, Quaternion, noise

# ---- colors
C.update(ice=(.93,.97,1), ice2=(.66,.83,.95), berg=(.60,.82,.95), penguin=(.20,.25,.38), beak=(1,.58,.20), chick=(.66,.70,.78),
  icing=(1,.985,.97), pink=(1,.60,.72), pink2=(1,.76,.83), candymint=(.62,.89,.79), minticing=(.76,.93,.85), biscuit=(.93,.73,.47), ginger=(.76,.46,.25), choco=(.47,.29,.22), lemon=(1,.84,.38), grape=(.72,.60,.95),
  duck=(1,.80,.20), duck2=(1,.72,.12), paper=(.98,.98,1), paper2=(.84,.89,.97),
  bloom1=(1,.70,.78), bloom2=(1,.82,.87), bloom3=(.98,.58,.70), stalk=(.45,.70,.42), swan=(1,.99,.98),
  sailsky=(.62,.82,.98),
  palm=(.34,.70,.42), palm2=(.50,.79,.45), bark=(.80,.61,.43), bark2=(.70,.51,.35), sandy=(.98,.88,.69), sandy2=(.93,.80,.58), castle=(.96,.80,.53), castle2=(.80,.61,.36), plank=(.84,.67,.49), plank2=(.79,.61,.43), plank3=(.88,.72,.54),
  rock=(.66,.65,.70), gravel=(.76,.72,.69), rail=(.52,.53,.60), meadow=(.80,.85,.58), sailred=(.93,.26,.28),
  moon1=(.71,.70,.79), moon2=(.62,.61,.71), moon3=(.53,.52,.63), moonroad=(.45,.44,.56), hull=(.95,.95,.97), foil=(1,.76,.33), sea=(.24,.52,.88), landmass=(.46,.76,.44),
  mown=(.80,.85,.50), mown2=(.75,.82,.45), dirt=(.86,.70,.51), dirt2=(.77,.60,.42), appleleaf=(.47,.69,.34), apple=(.95,.22,.24), hay=(.97,.79,.38), hay2=(.88,.67,.28), sack=(.90,.76,.55), denim=(.38,.52,.78),
  moss=(.52,.66,.40), moss2=(.45,.60,.37), humus=(.50,.39,.33), humus2=(.43,.33,.29), pebble=(.74,.71,.69), stemcream=(.98,.93,.84), capred=(.94,.25,.25), spine=(.47,.33,.25), fawn=(.93,.78,.60))
# What shines softly by itself: (color of the light, by night, by day)
SOFT=dict(cozy=((1,.78,.40),3.0,.35), ember=((1,.36,.08),3.2,.9), flame=((1,.60,.12),3.0,.8), flame2=((1,.86,.42),3.4,.9), gill=((1,.80,.52),1.3,0), spot=((1,.88,.66),.95,0),
  tealcap=((.30,.86,.82),.42,0), tealspot=((.70,1,.94),1.15,0), crystal=((.62,.42,1),.70,.20), crystal2=((.32,.86,.92),.62,.20), beacon=((1,.20,.18),3.5,1.0), sail1=((1,.42,.34),.42,0), sail2=((1,.88,.70),.55,0), sail3=((1,.70,.26),.50,0),
  sail4=((.40,.60,1),.42,0), sail5=((.36,.88,.72),.40,0), tentglow=((1,.50,.30),.55,0), tentglow2=((1,.78,.36),.55,0), pad=((.55,.90,1),1.6,.5), fluff=((.62,.70,1),.20,0), fluff2=((.52,.62,1),.17,0), far=((.86,.92,1),.55,.05))
C.update(cozy=(1,.80,.50), ember=(1,.42,.14), flame=(1,.62,.14), flame2=(1,.88,.46), gill=(.99,.88,.74), spot=(1,.97,.92), tealcap=(.36,.74,.74), tealspot=(.82,.97,.93), crystal=(.72,.58,1), crystal2=(.50,.88,.94), beacon=(1,.28,.26),
  sail1=(1,.34,.38), sail2=(1,.97,.92), sail3=(1,.74,.30), sail4=(.36,.58,.95), sail5=(.44,.82,.70), tentglow=(1,.42,.36), tentglow2=(1,.74,.32), pad=(.75,.94,1), fluff=(1,.995,.99), fluff2=(.88,.93,1), far=(1,1,1))
_plain=mat
def mat(n):
    "The town's clay, and the few things in the worlds that shine by themselves. Icing is white already, so no snow lies on it."
    global SNOW
    n=TINT.get(n,n)
    if n in mats: return mats[n]
    keep=SNOW; SNOW=n=="berg"; m=_plain(n); SNOW=keep
    if n in SOFT:
        b=m.node_tree.nodes["Principled BSDF"]; c,night,day=SOFT[n]
        b.inputs["Emission Color"].default_value=(*lin(c),1); b.inputs["Emission Strength"].default_value=night if NIGHT else day
    return m
_own_mat=mat
def mat(n): return _own_mat(n) if WORLDLY else _plain(n)
WORLDLY=False # on while a piece of the worlds is made, so the rest of the town stays as it is
def worldly(f):
    def g():
        global WORLDLY
        WORLDLY=True
        try: f()
        finally: WORLDLY=False
    return g

# ---- ways to shape things
def link(name,me):
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); return o
def paint(o,colors,pick):
    "More colors on one thing: pick(polygon) says which."
    for c in colors: o.data.materials.append(mat(c))
    for p in o.data.polygons: p.material_index=pick(p)
    return o
def soft(pts,n=8):
    "A smooth line through these points."
    pts=[Vector(p) for p in pts]; out=[]
    for i in range(len(pts)-1):
        a,b=pts[i],pts[i+1]; p=pts[i-1] if i else a*2-b; q=pts[i+2] if i+2<len(pts) else b*2-a
        for k in range(n):
            t=k/n; out.append(.5*((2*a)+(b-p)*t+(2*p-5*a+4*b-q)*t*t+(3*a-p-3*b+q)*t**3))
    return out+[pts[-1]]
def lathe(prof,c="cream",x=0,y=0,z=0,seg=96,n=8,wave=None,colors=None,pick=None,bend=True):
    "Turned on a wheel from (radius, height) points, bottom to top. wave(angle, part) changes the radius; pick(gore 0..seg, row part 0..1) the color."
    P=soft([(r,0,h) for r,h in prof],n) if bend else [Vector((r,0,h)) for r,h in prof]; R=len(P); v=[]; f=[]
    for j,p in enumerate(P):
        for i in range(seg):
            a=2*math.pi*i/seg; r=max(p.x,.0005)*(wave(a,j/(R-1)) if wave else 1); v.append((r*math.cos(a),r*math.sin(a),p.z))
    for j in range(R-1):
        for i in range(seg): k=(i+1)%seg; f.append((j*seg+i,j*seg+k,(j+1)*seg+k,(j+1)*seg+i))
    f.append(tuple((R-1)*seg+i for i in range(seg))) # open below, where nobody looks
    me=bpy.data.meshes.new("l"); me.from_pydata(v,[],f); me.update(); o=link("l",me); o.location=(x,y,z); finish(o,c,0)
    if colors: paint(o,colors,lambda p: pick(p.index%seg,(p.index//seg+.5)/(R-1)) if p.index<(R-1)*seg else 0)
    return o
def sweep(pts,radii,c="wood",colors=None,arms=0,twist=0,seg=32,n=10,caps=True):
    "A round thing along a line, thinner where you want. With arms it is striped like a candy cane."
    P=soft(pts,n); N=len(P); rr=[radii]*N if not isinstance(radii,(list,tuple)) else [ (lambda t,L: L[int(t)]*(1-t%1)+L[min(int(t)+1,len(L)-1)]*(t%1))(i/(N-1)*(len(radii)-1),radii) for i in range(N)]
    v=[]; f=[]; d=(P[1]-P[0]).normalized(); side=d.orthogonal().normalized(); far=0
    for i,p in enumerate(P):
        e=(P[min(i+1,N-1)]-P[max(i-1,0)]).normalized(); side=(side-e*side.dot(e)).normalized(); up=e.cross(side)
        if i: far+=(p-P[i-1]).length
        for k in range(seg): a=2*math.pi*k/seg+twist*far; v.append(p+(side*math.cos(a)+up*math.sin(a))*rr[i])
    for i in range(N-1):
        for k in range(seg): q=(k+1)%seg; f.append((i*seg+k,i*seg+q,(i+1)*seg+q,(i+1)*seg+k))
    me=bpy.data.meshes.new("w"); me.from_pydata(v,[],f+[tuple(reversed(range(seg))),tuple((N-1)*seg+k for k in range(seg))]); me.update(); o=link("w",me); finish(o,c,0)
    if arms: paint(o,colors,lambda p: 0 if p.index>=(N-1)*seg else 1 if (p.index%seg)*arms*2//seg%2 else 0)
    if caps: ball(rr[0],*P[0],c); ball(rr[-1],*P[-1],c)
    return o
def leaf(pts,widths,c,fold=.25,thick=.022,n=8,up=(0,0,1)):
    "A long leaf along a line, folded a little down its middle."
    P=soft(pts,n); N=len(P); v=[]; f=[]
    for i,p in enumerate(P):
        t=i/(N-1)*(len(widths)-1); w=widths[int(t)]*(1-t%1)+widths[min(int(t)+1,len(widths)-1)]*(t%1); e=(P[min(i+1,N-1)]-P[max(i-1,0)]).normalized(); s=e.cross(Vector(up)).normalized(); u=s.cross(e)
        v+= [p-s*w-u*w*fold,p,p+s*w-u*w*fold]
    for i in range(N-1):
        for k in(0,1): f.append((i*3+k,i*3+k+1,i*3+k+4,i*3+k+3))
    me=bpy.data.meshes.new("e"); me.from_pydata(v,[],f); me.update(); o=link("e",me); q=o.modifiers.new("t","SOLIDIFY"); q.thickness=thick; q.offset=0; return finish(o,c,thick*.45)
def cut(pts,thick,c,b=.03,hollow=None):
    "Flat shape in x and z, cut from a sheet. It faces the front."
    n=len(pts); y=thick/2; me=bpy.data.meshes.new("c"); me.from_pydata([(x,-y,z) for x,z in pts]+[(x,y,z) for x,z in pts],[],[tuple(range(n)),tuple(reversed(range(n,2*n)))]+[((i+1)%n,i,n+i,n+(i+1)%n) for i in range(n)])
    bm=__import__("bmesh"); q=bm.new(); q.from_mesh(me); bm.ops.recalc_face_normals(q,faces=q.faces); q.to_mesh(me); q.free(); me.update(); return finish(link("c",me),c,b)
def melt(parts,c,size=.035,rub=10):
    "Several lumps of clay pressed into one."
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    if len(parts)>1: bpy.ops.object.join()
    o=bpy.context.object; o.modifiers.clear(); m=o.modifiers.new("r","REMESH"); m.mode="VOXEL"; m.voxel_size=size; m.use_smooth_shade=True
    m=o.modifiers.new("s","SMOOTH"); m.factor=.5; m.iterations=rub; o.data.materials.clear(); o.data.materials.append(mat(c)); o.select_set(False); return o
def put(f,x=0,y=0,z=0,turn=0,s=1,tip=0,roll=0):
    "Makes something and sets it down: turned, tipped forward or rolled to the side, in degrees."
    before=set(bpy.data.objects); f(); e=bpy.data.objects.new("e",None); bpy.context.collection.objects.link(e)
    for o in set(bpy.data.objects)-before-{e}:
        if o.parent is None: o.parent=e
    e.location=(x,y,z); e.rotation_mode="ZYX"; e.rotation_euler=(math.radians(tip),math.radians(roll),math.radians(turn)); e.scale=(s,)*3; bpy.context.view_layer.update(); return e
def afloat(z=0):
    "Hides what is under the water."
    bpy.ops.mesh.primitive_plane_add(size=40,location=(0,0,z)); o=bpy.context.object; o.is_holdout=True; o.visible_diffuse=o.visible_glossy=o.visible_shadow=False
def ripple(half_x,half_y,c="foam",z=.0):
    "A soft ring of foam where it meets the water."
    o=lathe([(.78,0),(.86,.018),(1,.022),(1.1,.0)],c,seg=80); o.scale=(half_x,half_y,1); o.location.z=z; return o
def shine(x,y,z,power=7,color=(1,.62,.28),size=.12):
    "A lamp or a fire warms what is around it at night."
    if NIGHT: l=bpy.data.lights.new("p","POINT"); l.energy=power; l.color=color; l.shadow_soft_size=size; o=bpy.data.objects.new("p",l); bpy.context.collection.objects.link(o); o.location=(x,y,z)
FACE=30 # turned this far, a flat thing looks straight at you

# ---- the grounds: the same block, road and plots as ground(), other stuff
def base(road,path,plot,line=None,seam=.05):
    box(5.4,5.4,.1,z=-.2,c=road,b=.002); box(4.62,4.62,.1,z=-.15,c=path,b=.05)
    for x in(-1.04,1.04):
        for y in(-1.04,1.04): box(1.96,1.96,.1,x,y,-.1,plot,seam)
    if line:
        for s in(-1,1):
            for i in range(6): q=-2.25+.9*i; box(.42,.035,.012,q,s*2.68,-.1,line,0); box(.035,.42,.012,s*2.68,q,-.1,line,0)
def round_plots(rng,count,near=.80,far=.90):
    "Spots along the edges of the four plots, never in their middles."
    for px in(-1.04,1.04):
        for py in(-1.04,1.04):
            for _ in range(count):
                a=rng.choice((-1,1))*rng.uniform(near,far); b=rng.uniform(-.88,.88); u,v=(a,b) if rng.random()<.5 else (b,a); yield px+u,py+v
def ground_sweets():
    "Mint icing on biscuit, with sprinkles, and a road of pink wafer."
    base("pink2","biscuit","minticing","icing",.09); rng=random.Random(4)
    for i,(x,y) in enumerate(round_plots(rng,9)): o=sprinkle(("coral","lemon","grape","icing","sailsky")[i%5],.045,.013); o.location=(x,y,.01); o.rotation_euler=(math.pi/2,0,rng.uniform(0,3))
def sprinkle(c,l=.05,r=.016):
    o=cyl(r,l*2,0,0,-l,c,r*.95,n=16); return o
def ground_beach():
    "Sand, and a boardwalk where the road would be."
    base("plank2","sandy2","sandy",None,.06); rng=random.Random(2); w=.21; cs=("plank","plank3","plank","plank2")
    for s in(-1,1):
        for i in range(22):
            q=-2.31+.105+i*.21; box(w-.022,.385,.03,q,s*2.507,-.105,rng.choice(cs),.012); box(.385,w-.022,.03,s*2.507,q,-.105,rng.choice(cs),.012)
        for t in(-1,1): box(.38,.38,.032,s*2.505,t*2.505,-.105,"plank3",.012)
    for i,(x,y) in enumerate(round_plots(rng,3)):
        if i%3==0: ball(.035,x,y,.0,"pink2",(1,.8,.6))
        elif i%3==1: ball(.03,x,y,.0,"icing",(1.2,.8,.6))
        else:
            for k in range(5): a=k*2*math.pi/5+x; ball(.026,x+.028*math.cos(a),y+.028*math.sin(a),.0,"coral",(1,1,.5))
def hole(x,y,r,c1="moon2",c2="moon3"):
    lathe([(1.35*r,-.012),(1.16*r,.035*min(1,r*4)),(1.0*r,.055*min(1,r*4)),(.86*r,.03*min(1,r*4)),(.72*r,.006),(0,.004)],c1,x,y,0,seg=48,colors=[c2],pick=lambda k,t: 1 if t>.66 else 0)
def ground_moon():
    "Grey dust with small craters, and a packed track between lamps."
    base("moonroad","moon2","moon1",None,.10); rng=random.Random(9)
    for px in(-1.04,1.04):
        for py in(-1.04,1.04):
            for dx,dy,r in rng.sample([(-.70,.72,.13),(.74,-.66,.10),(.70,.74,.09),(-.76,-.70,.08),(-.74,.10,.07),(.12,-.78,.07)],3): hole(px+dx,py+dy,r)
    for s in(-1,1):
        for i in range(6): q=-2.25+.9*i; box(.20,.05,.014,q,s*2.68,-.1,"pad",.004); box(.05,.20,.014,s*2.68,q,-.1,"pad",.004)
def ground_orchard():
    "A mown meadow and a farm track with grass down its middle."
    base("dirt","dirt","mown",None,.07); rng=random.Random(3)
    for px in(-1.04,1.04):
        for py in(-1.04,1.04):
            for i in(-1,1): box(.38,1.88,.012,px+i*.57,py,-.006,"mown2",.005)
    for s in(-1,1):
        for q in(2.42,2.57): box(5.0,.06,.01,0,s*q,-.103,"dirt2",.004); box(.06,5.0,.01,s*q,0,-.103,"dirt2",.004)
        box(5.4,.07,.03,0,s*2.67,-.11,"mown2",.012); box(.07,5.4,.03,s*2.67,0,-.11,"mown2",.012)
    for i,(x,y) in enumerate(round_plots(rng,4)): ball(.026,x,y,.012,("icing","lemon","coral")[i%3]);
def ground_mushroom():
    "Moss, and a path of flat stones through old leaves."
    base("humus","humus2","moss",None,.12); rng=random.Random(5)
    for s in(-1,1):
        for i in range(15):
            q=-2.52+.36*i
            for swap in(0,1):
                r=rng.uniform(.10,.135); u=q+rng.uniform(-.03,.03); w=s*(2.52+rng.uniform(-.04,.04)); x,y=(u,w) if swap else (w,u)
                if swap or abs(q)<2.3: ball(r,x,y,-.1,"pebble",(1.12,.95,.26))
    for i,(x,y) in enumerate(round_plots(rng,5,.76,.88)):
        if i%5==0: put(lambda: toadstool(.05,.075,"capred"),x,y,0)
        else: ball(rng.uniform(.05,.09),x,y,0,"moss2",(1,1,.5))
def toadstool(r,h,cap,spots=0): cyl(r*.36,h,0,0,0,"stemcream",.004); lathe([(r*.4,h-.002),(r,h),(r*.92,h+r*.42),(r*.5,h+r*.78),(0,h+r*.86)],cap,seg=40)
def ground_railway():
    "The road is a railway here: a double track between blocks, on gravel."
    base("gravel","path","meadow",None,.05); d,q,R=2.5,.135,.42
    def loop(k,z,c,r): # a square with round corners
        P=[(sx*(d-R)+(R+k)*math.cos(a),sy*(d-R)+(R+k)*math.sin(a),z) for sx,sy,t in((1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)) for a in[(t+i/6)*math.pi/2 for i in range(7)]]; P.append(P[0])
        for a,b in zip(P,P[1:]): o=rod(a,b,r,c); ball_s(r,*a,c)
    for i in range(-12,13):
        w=i*.168
        for s in(-1,1): box(.075,.40,.03,w,s*d,-.105,"bark2",.008); box(.40,.075,.03,s*d,w,-.105,"bark2",.008)
    for sx,sy,t in((1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)):
        for i in(1,3,5): a=(t+i/6)*math.pi/2; box(.40,.07,.03,sx*(d-R)+R*math.cos(a),sy*(d-R)+R*math.sin(a),-.105,"bark2",.008,a)
    for k in(-q,q): loop(k,-.062,"rail",.020)
GROUNDS=dict(railway=ground_railway,sweets=ground_sweets,beach=ground_beach,moon=ground_moon,orchard=ground_orchard,mushroom=ground_mushroom)

# ---- January, Northern Lights. Everything in the air is code, so here is only what stands in the snow.
def arch(r,n=20,foot=0): return [(r*math.cos(math.pi*i/n),foot+r*math.sin(math.pi*i/n)) for i in range(n+1)]
def igloo():
    lathe([(1.18,0),(1.13,.05),(1.0,.09),(.6,.1),(0,.1)],"ice",seg=80)
    R,Z=.92,.88; lathe([(R*math.cos(a),Z*math.sin(a)) for a in[i*math.pi/2/14 for i in range(15)]],"ice",z=.04,bend=False)
    rows=[0,.30,.60,.90,1.2]
    for j,a in enumerate(rows[1:]): ring(R*math.cos(a)+.002,.017,0,0,.04+Z*math.sin(a),"ice2",axis="z")
    for j in range(4):
        n=(11,10,8,5)[j]
        for i in range(n):
            t=(i+.5*(j%2))*2*math.pi/n+.2; P=[((R+.002)*math.cos(q)*math.cos(t),(R+.002)*math.cos(q)*math.sin(t),.04+Z*math.sin(q)) for q in[rows[j]+(rows[j+1]-rows[j])*k/6 for k in range(7)]]
            sweep(P,.017,"ice2",n=2,seg=10,caps=False)
    def door():
        cut(arch(.46,24,.02)+[(-.46,0),(.46,0)],.62,"ice",.05).location.y=-.98
        for y in(-1.14,-.94): sweep([(x*1.0,y,z) for x,z in arch(.462,12,.02)],.017,"ice2",n=3,seg=10,caps=False)
        cut([(x,z) for x,z in arch(.31,24,.06)]+[(-.31,.03),(.31,.03)],.05,"cozy",.01).location.y=-1.285
        sweep([(x,-1.30,z) for x,z in [(.33,.04)]+arch(.33,12,.06)+[(-.33,.04)]],.05,"ice",n=3,seg=16)
    put(door,0,0,.02,16)
    put(lambda:(cyl(.025,.62,0,0,0,"wood",.005),cut([(0,.62),(0,.38),(.34,.5)],.03,"coral",.01)),0,0,.86,FACE)
    shine(.42,-1.62,.30,5)
def bird(c="penguin",scarf="coral",baby=False):
    lathe([(.12,.02),(.25,.08),(.30,.26),(.265,.50),(.215,.66),(.21,.78),(.17,.92),(.08,.985),(0,.995)],c,seg=56)
    lathe([(.09,.03),(.205,.09),(.262,.26),(.225,.47),(.13,.60),(0,.64)],"snow",y=-.055,seg=56)
    for s in(-1,1): ball(.068,s*.082,-.140,.818,"snow",(1,.75,1.12)); ball(.032,s*.080,-.183,.818,"dark",(1,.7,1.15)); o=ball(.13,s*.285,.01,.40,c,(.36,.8,1.75)); o.rotation_euler[1]=math.radians(-s*17); ball(.09,s*.11,-.15,.03,"beak",(1,1.35,.4))
    o=cyl(.055,.13,0,-.245,.755,"beak",.012,r2=.008,axis="y"); o.scale=(1.25,1,.8)
    if scarf: ring(.215,.052,0,0,.655,scarf,axis="z"); box(.10,.06,.26,.13,-.25,.42,scarf,.025)
def penguin(): put(lambda: bird(),-.12,.10,0,24,1.08); put(lambda: bird("chick",None),.36,.0,0,42,.60)
def crag(r,h,x,y,n=7,turn=0,top=.24,c="ice"):
    o=cyl(r,h,x,y,0,c,min(.09,r*.2),r2=r*top,n=n); o.rotation_euler[2]=turn; return o
def iceberg():
    ripple(.98,.80); afloat(.012)
    parts=[crag(.70,1.55,-.12,.10,7,.3,.20),crag(.50,.95,.44,-.08,6,.7,.34),crag(.40,.62,-.58,-.22,6,.1,.42),crag(.55,.30,.12,-.34,8,.2,.72)]
    o=melt(parts,"berg",.03,6); o.location.z=-.06
    n=o.modifiers.new("d","DECIMATE"); n.ratio=.012; b=o.modifiers.new("v","BEVEL"); b.width=.035; b.segments=3; b.limit_method="ANGLE"; b.angle_limit=.25
    ripple(.84,.68,"ice2",-.004)

# ---- February, Sugar Town
def swirl(R,depth,c1,c2,arms=3,turns=.85,seg=96,rows=36):
    "A lollipop: a flat sweet with a spiral all through it. It faces the front."
    v=[]; f=[]; m=[]
    for j in range(rows+1):
        t=j/rows*math.pi; r=R*math.sin(t); y=-depth*math.copysign(abs(math.cos(t))**.75,math.cos(t))
        for i in range(seg): a=2*math.pi*i/seg+turns*2*math.pi*(r/R)*(1); v.append((max(r,.0004)*math.cos(a),y,max(r,.0004)*math.sin(a)))
    for j in range(rows):
        for i in range(seg): k=(i+1)%seg; f.append((j*seg+i,j*seg+k,(j+1)*seg+k,(j+1)*seg+i)); m.append(i*arms*2//seg%2)
    me=bpy.data.meshes.new("s"); me.from_pydata(v,[],f); me.update(); o=finish(link("s",me),c1,0); o.data.materials.append(mat(c2))
    for p in o.data.polygons: p.material_index=m[p.index]
    return o
def bow(x,y,z,c,s=1):
    for k in(-1,1): o=ball(.085*s,x+k*.085*s,y,z+.01,c,(1.15,.5,.75)); o.rotation_euler[1]=math.radians(k*-18)
    ball(.042*s,x,y-.02,z,c)
def mound(r,c="icing",h=.07,x=0,y=0): return lathe([(r*1.08,0),(r,h*.5),(r*.72,h),(0,h*1.08)],c,x,y,0,seg=48)
def lollipop(R,h,c1,c2,arms,ribbon,turns=.8):
    sweep([(0,0,0),(0,0,h)],.042,"icing",caps=False); o=swirl(R,.10,c1,c2,arms,turns); o.location.z=h+R*.86; bow(0,-.05,h-.06,ribbon,1.1); mound(.2)
def lolly(): put(lambda: lollipop(.40,.62,"icing","pink",4,"coral"),0,0,0,FACE)
def lolly_b(): put(lambda: lollipop(.33,.74,"lemon","icing",5,"candymint",.55),-.12,.10,0,FACE+6); put(lambda: lollipop(.21,.30,"grape","icing",4,"pink",.7),.27,.0,0,FACE-8)
def sugared(r,h,c,seed=1):
    prof=[(r*.92,0),(r,.05*h),(r*.95,.28*h),(r*.80,.62*h),(r*.58,.88*h),(r*.28,.985*h),(0,h)]; lathe(prof,c,seg=64); rng=random.Random(seed); P=soft([(a,0,b) for a,b in prof],10)
    for i in range(int(150*r/.3)):
        p=P[int((rng.random()**.8)*(len(P)-1))]; a=rng.uniform(0,2*math.pi); ball_s(.011,p.x*math.cos(a),p.x*math.sin(a),p.z,"icing")
def ball_s(r,x,y,z,c):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=r,location=(x,y,z)); return finish(bpy.context.object,c,0)
def gumdrop(): put(lambda: sugared(.36,.62,"pink",1),-.04,.16); put(lambda: sugared(.23,.37,"lemon",2),.34,-.06); put(lambda: sugared(.18,.29,"candymint",3),-.32,-.14)
def hook(s,h,bend,c="coral"):
    P=[(0,0,0),(0,0,h*.5),(0,0,h)]+[(bend*(1-math.cos(a)),0,h+bend*math.sin(a)*1.05) for a in(.5,1.05,1.6,2.15,2.7,3.14)]+[(bend*2.02,0,h-.10)]
    return sweep(P,.078*s,"icing",["coral" if c=="coral" else c],1,-13/s,seg=48,n=10)
def cane(): put(lambda:(hook(1,.86,.21),bow(0,-.06,.44,"candymint",1.5)),-.12,0,0,FACE); mound(.24,x=-.12)
def slope(w,d,t,x,z,tilt,c): # half a roof
    o=box(w,d,t,0,0,-t/2,c,min(.06,t*.48)); o.rotation_euler[1]=math.radians(tilt); o.location=(x,0,z); return o
def gingerbread():
    "The best house in town: thick icing on the roof, sweets along the top, canes at the door."
    lathe([(1.24,0),(1.18,.05),(1.05,.09),(0,.1)],"icing",seg=80,wave=lambda a,t: 1+.035*math.sin(a*11)); z=.08
    W,D,Hh=1.24,1.08,.80; box(W,D,Hh,0,0,z,"ginger",.06); gable(W+.01,D,.74,0,0,z+Hh-.04,"ginger",.05)
    a=math.degrees(math.atan2(.74,W/2)); L=1.06
    for s in(-1,1):
        o=slope(L,D+.30,.15,s*.395,z+Hh+.44,s*a,"icing")
        for i in range(7): # icing that ran down the front and over the edge
            t=(i+.5)/7; r=(.085,.11,.075,.12,.09,.105,.08)[i]; x=s*(.02+t*.80); zz=z+Hh+.86-t*.80*math.tan(math.radians(a)); ball(r,x,-D/2-.135,zz-.09-r*.3,"icing",(1,.55,1.55))
        for i in range(8): y=-D/2-.10+i*(D+.20)/7; r=(.10,.075,.115,.085,.10,.08,.11,.09)[i]; ball(r,s*.79,y,z+Hh-.075-r*.30,"icing",(.62,1.25,1.5))
    for i,c in enumerate(("coral","candymint","lemon","grape","coral")): ball(.095,0,-D/2-.05+i*.295,z+Hh+.93,c,(1,1,1.15))
    box(.22,.22,.50,.42,.22,z+Hh+.36,"ginger",.03); box(.29,.29,.10,.42,.22,z+Hh+.84,"icing",.045); ball(.07,.50,.10,z+Hh+.82,"icing",(1,.6,1.5))
    f=-D/2
    cut([(-.17,z),(-.17,z+.34)]+[(-x,q) for x,q in arch(.17,14,z+.34)]+[(.17,z)][::1],.07,"choco",.02).location.y=f-.02
    sweep([(-.20,f-.05,z+.02),(-.20,f-.05,z+.34)]+[(-x*1.0,f-.05,q) for x,q in arch(.20,8,z+.34)][1:-1]+[(.20,f-.05,z+.34),(.20,f-.05,z+.02)],.032,"icing",n=5,seg=16); ball(.028,.09,f-.075,z+.27,"lemon")
    for s in(-1,1):
        put(lambda: hook(.62,.50,s*.10),s*.33,f-.14,z,0)
        cyl(.115,.05,s*.44,f-.01,z+.60,"warm",.01,axis="y"); ring(.125,.028,s*.44,f-.035,z+.60,"icing")
    cyl(.125,.05,0,f-.01,z+1.06,"warm",.01,axis="y"); ring(.135,.03,0,f-.035,z+1.06,"icing")
    box(.05,.34,.32,W/2,-.02,z+.28,"warm",.03)
    for q in(-1,1): box(.07,.045,.40,W/2+.01,-.02+q*.185,z+.24,"icing",.02); box(.07,.42,.045,W/2+.01,-.02,z+.42+q*.175,"icing",.02)
    for i in range(4): ball(.05,W/2+.01,-.44+i*.29,z+.09,("pink","candymint","lemon","pink")[i],(.7,1,1))
    for x,y,r,h,c in((-.86,-.50,.17,.27,"candymint"),(.90,-.52,.15,.24,"pink"),(-.66,-.78,.11,.17,"lemon")): put(lambda: sugared(r,h,c,int(r*100)),x,y,z)
    shine(0,-1.05,.62,5); shine(1.05,-.05,.55,3)
def donut():
    R,r=.50,.255; Z=.72
    def body():
        o=ring(R,r,0,0,0,"biscuit"); v=[]; f=[]; N,M=120,28; rng=random.Random(8)
        wave=[1.36+.17*math.sin(i*2*math.pi/N*7)+.09*math.sin(i*2*math.pi/N*3+1) for i in range(N)]
        for i in range(N):
            u=2*math.pi*i/N
            for j in range(M+1):
                q=(j/M*2-1); a=-math.pi/2+q*wave[i]; k=r+.034*(1-abs(q)**5)-.004; v.append(((R+k*math.cos(a))*math.cos(u),k*math.sin(a),(R+k*math.cos(a))*math.sin(u)))
        for i in range(N):
            for j in range(M): k=(i+1)%N; f.append((i*(M+1)+j,i*(M+1)+j+1,k*(M+1)+j+1,k*(M+1)+j))
        me=bpy.data.meshes.new("i"); me.from_pydata(v,[],f); me.update(); finish(link("i",me),"pink",0)
        for i in range(46):
            u=i*2.39996; a=-math.pi/2+(rng.random()**.7*2.1-1.0); k=r+.036; p=Vector(((R+k*math.cos(a))*math.cos(u),k*math.sin(a),(R+k*math.cos(a))*math.sin(u))); nrm=Vector((math.cos(a)*math.cos(u),math.sin(a),math.cos(a)*math.sin(u)))
            t=nrm.orthogonal().normalized(); t.rotate(Quaternion(nrm,rng.uniform(0,6.28))); rod(p-t*.034,p+t*.034,.016,("icing","lemon","sailsky","candymint","coral")[i%5])
    put(body,0,0,Z,FACE+8,1,-7); mound(.46,"icing",.10)

# ---- March, Puddle Days
def bigduck():
    "A rubber duck the size of a house. It looks over at the town."
    ripple(1.10,.92); afloat(.012)
    def body():
        melt([ball(.72,0,0,.26,"duck",(1.18,.98,.66)),ball(.50,.12,0,.62,"duck",(1,1,.7)),ball(.30,.32,0,.92,"duck",(1,1,1)),ball(.36,-.56,0,.44,"duck",(1,.85,.7)),sweep([(-.40,0,.40),(-.78,0,.56),(-1.02,0,.90)],[.34,.24,.05],"duck"),ball(.50,.38,0,1.32,"duck",(1,.96,.95))],"duck",.03,14)
        for s in(-1,1):
            melt([ball(.36,.02,s*.60,.48,"duck2",(1.15,.42,.70)),sweep([(.0,s*.62,.50),(-.32,s*.68,.60),(-.60,s*.70,.78)],[.20,.17,.05],"duck2")],"duck2",.02,14)
            ball(.078,.755,s*.27,1.455,"dark",(.75,.8,1.15)); ball(.024,.822,s*.262,1.50,"snow")
        melt([ball(.20,.90,0,1.24,"beak",(1.1,1.25,.42)),ball(.13,1.04,0,1.265,"beak",(1.1,1.3,.42)),ball(.15,.88,0,1.16,"beak",(1.0,1.1,.38))],"beak",.018,5)
    put(body,0,0,-.02,-22)
def canopy(r,h,c,n=8,colors=None,pick=None,sag=.10,thick=.03):
    "An open umbrella with its cloth hanging in from rib to rib."
    S=n*12; v=[]; f=[]; R=20
    for j in range(R+1):
        t=j/R
        for i in range(S):
            a=2*math.pi*i/S; q=abs(math.cos(a*n/2)); k=1-sag*t*(1-q)*.9; v.append((r*math.sin(t*1.45)/math.sin(1.45)*k*math.cos(a),r*math.sin(t*1.45)/math.sin(1.45)*k*math.sin(a),h*(math.cos(t*1.45)-math.cos(1.45))/(1-math.cos(1.45))+.09*t*t*(1-q)*r))
    for j in range(R):
        for i in range(S): k=(i+1)%S; f.append((j*S+i,(j+1)*S+i,(j+1)*S+k,j*S+k))
    me=bpy.data.meshes.new("u"); me.from_pydata(v,[],f); me.update(); o=link("u",me); q=o.modifiers.new("t","SOLIDIFY"); q.thickness=thick; q.offset=1; finish(o,c,0)
    if colors: paint(o,colors,lambda p: 1 if pick(int(((p.index%S)/S*n+.5)%n)) else 0)
    return o
def boot(c="lemon"):
    melt([cyl(.105,.34,0,0,.06,c,.02),ball(.11,.02,-.02,.09,c,(1,1,.85)),ball(.115,.02,-.15,.085,c,(.95,1.25,.75))],c,.016,6); ring(.105,.022,0,0,.395,c,axis="z"); box(.21,.37,.045,.01,-.09,0,"duck2",.02); cyl(.088,.02,0,0,.40,"dark",0)
def umbrella():
    def all_():
        r,h,z=.88,.52,1.14; canopy(r,h,"coral",8,["rose"],lambda g: g%2,.10,.04).location.z=z; lathe([(.055,0),(.05,.05),(.022,.10),(.018,.20),(0,.215)],"lemon",z=z+h+.01,seg=24); cyl(.030,z+h,0,0,0,"wood",.006)
        for i in range(8): a=i*math.pi/4; ball(.034,(r+.01)*math.cos(a),(r+.01)*math.sin(a),z+.015,"lemon"); rod((0,0,z+.10),(r*.55*math.cos(a),r*.55*math.sin(a),z+h*.62),.012,"icing")
    put(all_,-.10,.16,0,FACE+22,1,-4,-13); put(boot,.40,-.10,0,44,1.05); put(boot,.16,-.30,0,18,1.05); mound(.15,"sage",.05,-.10,.16)
def paperboat():
    ripple(.72,.46); afloat(.02)
    def fold():
        A,B=(-.74,0,.50),(.74,0,.50); k1,k2=(-.36,0,-.06),(.36,0,-.06)
        for s in(-1,1):
            m=(0,s*.30,.27); me=bpy.data.meshes.new("p"); me.from_pydata([A,k1,k2,B,m],[],[(0,1,4),(1,2,4),(2,3,4)]); me.update(); o=link("p",me); q=o.modifiers.new("t","SOLIDIFY"); q.thickness=.028; q.offset=0; o.data.materials.append(mat("paper")); b=o.modifiers.new("b","BEVEL"); b.width=.009; b.segments=2
        me=bpy.data.meshes.new("t"); me.from_pydata([(-.36,-.15,.14),(.36,-.15,.14),(0,0,.98),(-.36,.15,.14),(.36,.15,.14)],[],[(0,1,2),(4,3,2),(3,0,2),(1,4,2)]); me.update(); o=link("t",me); o.data.materials.append(mat("paper")); o.data.materials.append(mat("paper2"))
        for p in o.data.polygons: p.material_index=1 if p.index==1 else 0
        b=o.modifiers.new("b","BEVEL"); b.width=.014; b.segments=3
        rod((0,0,.96),(0,0,1.18),.012,"wood"); cut([(0,1.18),(0,1.0),(.20,1.09)],.018,"coral",.004)
    put(fold,0,0,0,-14)

# ---- April, Blossom
def cherry():
    "One grand old tree, and what has fallen from it."
    lathe([(.80,0),(.74,.014),(.5,.02),(0,.022)],"bloom2",seg=80,wave=lambda a,t: 1+.07*math.sin(a*5)+.06*math.sin(a*3+1)); rng=random.Random(6)
    sweep([(.05,0,0),(.10,0,.30),(-.02,.0,.62),(.04,0,.95)],[.20,.135,.115,.10],"wood",seg=28)
    for a in(.4,2.3,4.2,5.5): sweep([(.05+.02*math.cos(a),.02*math.sin(a),.16),(.05+.16*math.cos(a),.16*math.sin(a),.05),(.05+.34*math.cos(a),.34*math.sin(a),-.01)],[.10,.07,.03],"wood",seg=16)
    for x,y,z in((-.66,-.10,1.18),(.66,-.12,1.24),(.10,.50,1.4),(-.12,-.42,1.42)): sweep([(.0,0,.66),(x*.5,y*.5,.92),(x,y,z)],[.085,.06,.035],"wood",seg=18)
    parts=[]
    for cx,cy,cz,R,H,n in((0,.06,1.74,.62,.50,22),(-.62,-.06,1.38,.40,.30,12),(.66,-.08,1.44,.40,.30,12),(.02,-.42,1.46,.36,.28,10)):
        parts.append(ball(R*.95,cx,cy,cz,"bloom1",(1,1,H/R)))
        for i in range(n): q=1-2*(i+.5)/n; t=i*2.399963+cx; k=math.sqrt(1-q*q); parts.append(ball(R*rng.uniform(.34,.46)*(1 if n>12 else 1.05),cx+R*.92*k*math.cos(t),cy+R*.92*k*math.sin(t),cz+H*.92*q,"bloom1"))
    o=melt(parts,"bloom1",.032,3); m=mat("bloom1").copy(); o.data.materials[0]=m; t=m.node_tree; g=t.nodes.new("ShaderNodeNewGeometry"); x=t.nodes.new("ShaderNodeSeparateXYZ"); y=t.nodes.new("ShaderNodeSeparateXYZ"); k=t.nodes.new("ShaderNodeMath"); k.operation="MULTIPLY_ADD"; k.inputs[1].default_value=.42; ramp=t.nodes.new("ShaderNodeValToRGB"); w=t.nodes.new("ShaderNodeMapRange"); w.inputs["From Min"].default_value=.75; w.inputs["From Max"].default_value=2.7
    e=ramp.color_ramp.elements; e[0].position=.05; e[0].color=(*lin(C["bloom3"]),1); e[1].position=.95; e[1].color=(*lin(C["bloom2"]),1); q=e.new(.45); q.color=(*lin(C["bloom1"]),1)
    for a_,b_ in((g.outputs["Position"],x.inputs[0]),(g.outputs["Normal"],y.inputs[0]),(y.outputs["Z"],k.inputs[0]),(x.outputs["Z"],k.inputs[2]),(k.outputs[0],w.inputs["Value"]),(w.outputs[0],ramp.inputs[0]),(ramp.outputs[0],t.nodes["Principled BSDF"].inputs["Base Color"])): t.links.new(a_,b_)
    for i in range(46): a=rng.uniform(0,6.28); q=rng.uniform(.3,1.12); o=ball(.036,q*math.cos(a),q*math.sin(a),.02,("bloom1","bloom3","bloom2")[i%3],(1.2,.8,.35)); o.rotation_euler[2]=a
def tulip(c,h,lean=0):
    sweep([(0,0,0),(lean*.3,0,h*.5),(lean,0,h)],.022,"stalk",seg=12); n=3
    lathe([(.0,0),(.075,.02),(.105,.10),(.098,.18),(.080,.235),(.055,.225),(.03,.12)],c,lean,0,h-.01,seg=60,wave=lambda a,t: 1+.05*math.cos(a*3))
    for k in range(3): a=k*2*math.pi/3+.3; o=ball(.062,lean+.047*math.cos(a),.047*math.sin(a),h+.185,c,(1,1,1.45))
    for s in(-1,1): leaf([(0,0,.0),(s*.07,-.03,.16),(s*.15,-.05,.30)],[.035,.05,.004],"stalk",.4,.016)
def tulips():
    lathe([(.52,0),(.47,.05),(.32,.09),(0,.1)],"sage",0,.06,seg=56,wave=lambda a,t: 1+.05*math.sin(a*4))
    for i,(x,y,h,c) in enumerate(((-.34,.10,.46,"coral"),(-.10,.24,.56,"lemon"),(.18,.20,.50,"pink"),(.38,.04,.42,"coral"),(-.20,-.12,.40,"pink"),(.08,-.04,.48,"snow"),(.24,-.24,.34,"lemon"),(-.02,-.34,.32,"coral"))): put(lambda: tulip(c,h*1.12,.03*(-1)**i),x*.92,y*.78+.08,.06,i*50)
def swan():
    ripple(.84,.56); afloat(.012)
    def body():
        melt([ball(.42,-.05,0,.14,"swan",(1.45,.86,.62)),ball(.26,.30,0,.22,"swan",(1.1,.9,.8)),ball(.20,-.58,0,.28,"swan",(1.1,.8,.6)),ball(.09,-.78,0,.40,"swan",(1,.9,.8)),
          sweep([(.40,0,.22),(.60,0,.44),(.55,0,.74),(.42,0,.98),(.46,0,1.17),(.60,0,1.19)],[.15,.11,.08,.07,.075,.09],"swan",seg=24),ball(.115,.60,0,1.19,"swan",(1.2,.95,.95))],"swan",.02,8)
        for s in(-1,1):
            for k,(r,x,z) in enumerate(((.34,-.14,.34),(.26,-.34,.42),(.17,-.54,.50))): o=ball(r,x,s*.27,z,"swan",(1.25,.30,.62)); o.rotation_euler=(math.radians(s*-16),math.radians(20),math.radians(s*8))
            ball(.024,.665,s*.098,1.225,"dark")
        ball(.055,.715,0,1.175,"dark",(.9,.9,.8)); o=cyl(.052,.17,.80,0,1.15,"beak",.012,r2=.022,axis="x"); o.scale=(1,1.1,.75)
    put(body,0,0,-.02,-26)

# ---- May, Cloud Kingdom
def puff():
    "A little cloud on a stem."
    sweep([(0,0,0),(.02,0,.24),(0,0,.46)],[.075,.052,.05],"bark",seg=20)
    for x,y,z,r,c in((-.24,.02,.62,.22,"fluff2"),(.26,-.02,.64,.21,"fluff2"),(0,.08,.72,.30,"fluff"),(.02,-.14,.60,.22,"fluff"),(-.15,-.04,.88,.23,"fluff"),(.16,.0,.90,.21,"fluff"),(.0,-.02,1.06,.19,"fluff")): ball(r,x,y,z,c,(1.06,1,.92))
def billow():
    "A bank of cloud to lie along the shore, so the island floats in it."
    for x,y,z,r,c in((-.98,.02,.16,.30,"fluff2"),(-.60,-.16,.26,.38,"fluff"),(-.42,.24,.40,.42,"fluff2"),(.02,-.20,.30,.44,"fluff"),(.08,.22,.56,.46,"fluff"),(.52,.16,.42,.42,"fluff2"),(.62,-.18,.24,.36,"fluff"),(1.02,.0,.14,.29,"fluff2"),(-.26,-.42,.12,.28,"fluff"),(.36,-.44,.12,.27,"fluff"),(-1.22,-.06,.06,.17,"fluff"),(1.26,-.04,.05,.16,"fluff")): ball(r,x,y,z,c,(1.1,1,.86))
def air_balloon(colors,pick,trim,gores=16):
    "Cloth over hot air, a basket under it. By night the flame lights it from inside."
    prof=[(.17,.62),(.30,.76),(.54,1.06),(.74,1.42),(.82,1.80),(.72,2.20),(.44,2.48),(.16,2.58),(0,2.60)]
    lathe(prof,colors[0],seg=gores*8,n=8,wave=lambda a,t: 1+.030*abs(math.sin(a*gores/2)),colors=colors[1:],pick=lambda k,t: pick(k//8,t))
    cyl(.175,.06,0,0,.58,trim,.015); ring(.165,.022,0,0,.40,"wood",axis="z"); lathe([(.125,0),(.155,.05),(.165,.36),(.16,.40)],"hay2",seg=40,bend=False); ring(.168,.026,0,0,.10,"bark2",axis="z"); ring(.17,.034,0,0,.38,"bark2",axis="z"); cyl(.05,.07,0,0,.44,"flame2",.01)
    for i in range(4): a=i*math.pi/2+.5; rod((.15*math.cos(a),.15*math.sin(a),.38),(.165*math.cos(a),.165*math.sin(a),.60),.012,"dark")
def aerostat(): air_balloon(["sail1","sail2","sail3"],lambda g,t: 2 if .50<t<.62 else g%2,"honey")
def aerostat_b(): air_balloon(["sail4","sail2","sail3"],lambda g,t: 1 if (g+int(t*8))%2 and .25<t<.86 else 0,"honey")
def aerostat_c(): air_balloon(["sail3","sail2","sail5"],lambda g,t: 2 if t<.34 else 1 if t<.44 else 0 if t<.78 else 2,"mint")
def kite():
    def all_():
        T,Bt,Lp,Rp,M=(0,0,1.98),(0,0,.78),(-.44,0,1.50),(.44,0,1.50),(0,-.13,1.50)
        for a,b,c in((T,Lp,"coral"),(T,Rp,"lemon"),(Bt,Lp,"lemon"),(Bt,Rp,"coral")):
            me=bpy.data.meshes.new("k"); me.from_pydata([a,b,M],[],[(0,1,2)]); me.update(); o=link("k",me); q=o.modifiers.new("t","SOLIDIFY"); q.thickness=.035; q.offset=0; finish(o,c,.01)
        rod((0,-.13,1.98-.0),(0,-.13,1.5),.001,"wood"); P=[(0,0,.80),(.10,0,.60),(-.04,0,.40),(.10,0,.20),(.0,0,.02)]; sweep(P,.013,"snow",seg=10)
        for (x,y,z),c in zip(P[1:],("coral","lemon","sailsky","coral")): bow(x,y-.01,z,c,.85)
    put(all_,0,0,0,FACE,1,0,14)

# ---- June, Beach Days
def palm_tree(P,r,crown,size=1,seed=1,turn=0):
    "A trunk of rings, eight long leaves and three coconuts."
    line=soft(P,6); rng=random.Random(seed); N=len(line)
    for i in range(N-1):
        a,b=line[i],line[i+1]; t=i/(N-1); q=r*(1-.42*t); d=b-a; bpy.ops.mesh.primitive_cone_add(vertices=28,radius1=q*.86,radius2=q*1.10,depth=d.length*1.12,location=(a+b)/2); o=bpy.context.object; o.rotation_mode="QUATERNION"; o.rotation_quaternion=d.to_track_quat("Z","Y"); finish(o,"bark" if i%2 else "bark2",.012)
    x,y,z=line[-1]
    for i in range(9):
        a=turn+i*2*math.pi/9+rng.uniform(-.1,.1); L=size*rng.uniform(.62,.74); up=.20*size if i%2 else .08*size; u,w=math.cos(a),math.sin(a)
        leaf([(x,y,z-.01),(x+u*L*.42,y+w*L*.42,z+up),(x+u*L*.82,y+w*L*.82,z+up*.35),(x+u*L*1.04,y+w*L*1.04,z-.24*size)],[.035,.105*size,.095*size,.006],"palm2" if i%3==0 else "palm",.42,.022)
    for i in range(3): a=i*2.1-1.2; ball(.068*size,x+.085*math.cos(a),y+.085*math.sin(a),z-.055,"choco")
def palm(): palm_tree([(0,0,-.02),(.05,0,.34),(.16,.0,.78),(.34,0,1.22)],.085,None,1,1); mound(.22,"sandy2",.06)
def palm_b():
    palm_tree([(0,.02,-.02),(-.06,0,.30),(-.18,0,.64),(-.36,0,.92)],.085,None,.86,2,.3); palm_tree([(.08,-.02,-.02),(.14,-.02,.18),(.26,-.04,.38),(.42,-.06,.54)],.07,None,.66,5,.1); mound(.27,"sandy2",.07)
def bucket_tower(x,y,r,h,z=0,teeth=8,c="castle"):
    cyl(r,h,x,y,z,c,.03,r2=r*.84); cyl(r*.93,.07,x,y,z+h-.02,c,.02)
    for i in range(teeth): a=i*2*math.pi/teeth+.2; box(r*.40,r*.34,.10,x+r*.76*math.cos(a),y+r*.76*math.sin(a),z+h+.03,c,.02,a+math.pi/2)
def flaglet(x,y,z,c,h=.36):
    cyl(.016,h,x,y,z,"icing",.004); put(lambda: cut([(0,h),(0,h-.18),(.24,h-.09)],.022,c,.006),x,y,z,FACE)
def sandcastle():
    lathe([(1.16,0),(1.08,.06),(.92,.13),(.5,.15),(0,.15)],"sandy2",seg=80,wave=lambda a,t: 1+.03*math.sin(a*5)); z=.12
    box(1.06,.92,.44,0,.04,z,"castle",.05)
    for i in range(4): box(.15,.12,.11,-.36+.24*i,-.38,z+.42,"castle",.025); box(.12,.15,.11,.49,-.26+.2*i,z+.42,"castle",.025)
    for x,y in((-.56,-.42),(.56,-.42),(.56,.48),(-.56,.48)): bucket_tower(x,y,.235,.68,z)
    bucket_tower(0,.10,.36,1.02,z,10); bucket_tower(0,.10,.22,.42,z+1.0,7); flaglet(0,.10,z+1.46,"coral",.46); flaglet(.56,-.42,z+.72,"sailsky",.32); flaglet(-.56,-.42,z+.72,"sailsky",.32)
    cut([(-.14,z),(-.14,z+.20)]+[(-x,q) for x,q in arch(.14,14,z+.20)]+[(.14,z)],.05,"castle2",.01).location.y=-.425
    for x,h in((-.12,.80),(.13,.80)): box(.075,.05,.15,x,-.215,z+h,"castle2",.02)
    box(.05,.09,.16,.785,-.42+.0,z+.36,"castle2",.02)
    for x,y,c in((-.30,-.72,"icing"),(.34,-.76,"pink2"),(.02,-.84,"icing")): ball(.05,x,y,.13,c,(1.2,1,.6))
    def pail(): lathe([(.12,0),(.13,.02),(.17,.26),(.175,.28),(.15,.27),(.12,.1),(0,.1)],"coral",seg=48,bend=False); ring(.172,.018,0,0,.275,"icing",axis="z"); sweep([(-.17,0,.27),(-.10,-.09,.13),(.10,-.09,.13),(.17,0,.27)],.012,"icing",seg=10)
    put(pail,.98,-.50,.06,20,1.05)
    put(lambda:(cyl(.022,.36,0,0,.16,"sailsky",.006),box(.13,.03,.20,0,0,0,"sailsky",.02),ball(.04,0,0,.53,"sailsky",(1.7,.8,.7))),-.92,-.42,.05,FACE,1,0,10)
def parasol():
    put(lambda:(box(.62,1.16,.035,0,0,0,"icing",.016),*[box(.625,.13,.037,0,-.42+.28*i,0,"sailsky",.012) for i in range(4)],box(.44,.20,.10,0,.44,.03,"coral",.05)),-.26,-.10,.0,-14)
    def top():
        o=canopy(.86,.40,"coral",8,["icing"],lambda g: g%2,.05,.035); o.location.z=1.26; ball(.05,0,0,1.69,"icing"); cyl(.032,1.66,0,0,.0,"icing",.008)
    put(top,.26,.18,0,FACE,1,7,-9)
    def beachball(): o=ball(.20,0,0,0,"icing"); paint(o,["coral","lemon","sailsky"],lambda p: [1,0,2,0,3,0][int((math.atan2(p.center.y,p.center.x)+math.pi)/(2*math.pi)*6)%6])
    put(beachball,.56,-.62,.19,20,1,30,20); mound(.17,"sandy2",.06,.26,.18)
def board(c,band,w=.21,h=1.42,stripe=False):
    P=[(w*math.sin(t*math.pi)**.62*(1-.18*(t-.42)),h*t) for t in[i/26 for i in range(27)]]; pts=P+[(-x,z) for x,z in reversed(P[1:-1])]
    cut(pts,.055,c,.024)
    if stripe: inner=[(x*.20,.03+z*.955) for x,z in P]; cut(inner+[(-x,z) for x,z in reversed(inner[1:-1])],.064,band,.004)
    else:
      for t in(.66,.74): k=w*math.sin(t*math.pi)**.62*(1-.18*(t-.42))*.985; box(k*2,.063,.07,0,0,h*t,band,.006)
def surfboards():
    for i,(c,b,x,y,r,h) in enumerate((("coral","icing",-.50,.10,-9,1.36),("lemon","coral",-.02,.02,-1,1.56),("sailsky","icing",.46,-.08,8,1.30))): put(lambda: board(c,b,.215,h,i==1),x*.92,y-x*.30,.0,FACE-4,1,-5,r)
    lathe([(.80,0),(.72,.05),(.5,.09),(0,.1)],"sandy2",seg=60,wave=lambda a,t: 1+.04*math.sin(a*4)).scale=(1,.62,1); ball(.05,.36,-.46,.03,"pink2",(1.2,1,.6))

# ---- July, Summer Camp
def tongue(r,h,c,x=0,y=0,z=0,lean=(0,0),turn=0):
    P=[(0,0),(.62,.02),(.98,.16),(1,.30),(.74,.50),(.42,.70),(.16,.88),(.0,1)]; o=lathe([(a*r,b*h) for a,b in P],c,x,y,z,seg=40,wave=lambda a,t: 1+.05*math.cos(a*3+t*4))
    for v in o.data.vertices: t=(v.co.z/h)**2; v.co.x+=lean[0]*t; v.co.y+=lean[1]*t
    o.rotation_euler[2]=turn; return o
def log(a,b,r,c="bark2",end="hay"):
    a,b=Vector(a),Vector(b); rod(a,b,r,c); d=(b-a).normalized()
    for p,s in((a,-1),(b,1)): rod(p+d*s*-.01,p+d*s*.012,r*.80,end)
def campfire():
    lathe([(.67,0),(.60,.03),(.4,.045),(0,.05)],"humus2",seg=56)
    for i in range(10): a=i*2*math.pi/10; ball(.125,.52*math.cos(a),.52*math.sin(a),.07,("rock","pebble","moon3")[i%3],(1.12,.92,.82)).rotation_euler[2]=a
    for i in range(5): a=i*2*math.pi/5+.4; log((.40*math.cos(a),.40*math.sin(a),.07),(-.07*math.cos(a),-.07*math.sin(a),.40),.065,"bark2","hay2")
    ball(.24,0,0,.10,"ember",(1,1,.5)); tongue(.30,1.18,"ember",0,.05,.10,(.10,0)); tongue(.20,.74,"ember",.19,-.02,.10,(.12,-.02),.6); tongue(.20,.66,"ember",-.20,.0,.10,(-.12,0),1.1); tongue(.205,.86,"flame",.02,-.13,.09,(-.05,-.02),.2); tongue(.125,.54,"flame2",.03,-.25,.09,(.03,0))
    put(lambda: log((-.44,0,.13),(.44,0,.13),.13),-.86,.22,0,72); put(lambda: log((-.44,0,.13),(.44,0,.13),.13),.34,-.90,0,14)
    rod((.72,-.70,.26),(.26,-.26,.72),.016,"bark2"); ball(.058,.27,-.27,.72,"icing",(1,1,1.1)); ball(.055,.35,-.35,.64,"icing",(1,1,1.1))
    shine(.05,-.35,.62,16,(1,.45,.14),.2); shine(0,.0,1.3,8,(1,.45,.14),.2)
def tent():
    "Two sheets over a pole, with the lamp on inside."
    W,D,h=1.42,1.42,1.12
    def all_():
        gable(W,D,h,0,0,0,"tentglow",.035); f=-D/2; cut([(-W*.30,.02),(W*.30,.02),(0,h*.80)],.03,"cozy",.004).location.y=f-.008
        for s in(-1,1): o=cut([(s*W*.27,.0),(s*W*.445,.0),(s*W*.40,.06),(s*.03,h*.86),(s*.0,h*.86)],.055,"icing",.02); o.location.y=f-.035
        rod((0,f-.10,h-.05),(0,D/2+.10,h-.05),.028,"bark2"); rod((0,f-.045,0),(0,f-.045,h+.02),.026,"bark2")
        for s in(-1,1):
            for y in(f+.12,D/2-.12): rod((s*W*.46,y,.08),(s*(W/2+.16),y,.0),.012,"icing"); cyl(.02,.09,s*(W/2+.16),y,0,"wood",.004)
        box(W*.62,.36,.03,0,f-.20,0,"lemon",.014)
    put(all_,0,.04,0,8)
    shine(.12,-1.15,.42,5)
def tent_b():
    def all_():
        S=96; prof=[(.80*math.cos(a),.80*math.sin(a)) for a in[i*math.pi/2/16 for i in range(17)]]; lathe(prof,"tentglow2",seg=S,bend=False,wave=lambda a,t: 1+.012*abs(math.sin(a*3)),colors=["sailsky"],pick=lambda k,t: 1 if t<.16 else 0)
        for a in(0,60,120): t=math.radians(a); sweep([(.812*math.cos(q)*math.cos(t),.812*math.cos(q)*math.sin(t),.812*math.sin(q)) for q in[i*math.pi/12 for i in range(13)]],.022,"icing",n=3,seg=12)
        put(lambda:(cut([(x,z) for x,z in arch(.30,20,.16)]+[(-.30,.03),(.30,.03)],.20,"icing",.03),cut(arch(.235,20,.16)+[(-.235,.03),(.235,.03)],.22,"cozy",.02),box(.50,.30,.03,0,-.22,0,"sailsky",.012)),0,-.70,0)
    put(all_,0,0,0,18)
def canoe():
    ripple(1.06,.40); afloat(.012)
    def hull():
        N=44; M=16; v=[]; f=[]; L=1.02
        for i in range(N+1):
            u=i/N*2-1; w=.27*max(0,1-abs(u)**2.6)**.62+.006; top=.27+.22*abs(u)**3.2; bot=.26*abs(u)**6
            for j in range(M+1): a=math.pi*j/M; v.append((u*L*(1+.03*math.sin(a)*-1),-w*math.cos(a),top-(top-bot)*math.sin(a)**.75))
        for i in range(N):
            for j in range(M): k=M+1; f.append((i*k+j,(i+1)*k+j,(i+1)*k+j+1,i*k+j+1))
        me=bpy.data.meshes.new("h"); me.from_pydata(v,[],f); me.update(); o=link("h",me); q=o.modifiers.new("t","SOLIDIFY"); q.thickness=.045; q.offset=1; q.use_rim=True; o.data.materials.append(mat("sailred")); o.data.materials.append(mat("hay2")); q.material_offset=0; q.material_offset_rim=0
        for p in o.data.polygons: p.use_smooth=True
        for x in(-.42,.34): box(.10,.50,.035,x,0,.21,"bark2",.012)
        for s in(-1,1): sweep([(u*L,s*(.27*max(0,1-abs(u)**2.6)**.62+.012),.275+.22*abs(u)**3.2) for u in[i/10*2-1 for i in range(11)]],.022,"hay2",n=4,seg=12)
        rod((-.30,-.34,.30),(.52,.30,.36),.020,"bark2"); o=ball(.12,.62,.375,.367,"lemon",(1.5,.72,.18)); o.rotation_euler[2]=math.radians(38)
    put(hull,0,0,-.05,-10)

# ---- August, Moon Base
def boulder(r,x,y,seed,c="moon1",s=(1,1,.8),dents=5):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5,radius=1); o=bpy.context.object; rng=random.Random(seed); D=[(Vector((rng.uniform(-1,1),rng.uniform(-1,.4),rng.uniform(-.1,1))).normalized(),rng.uniform(.18,.34)) for _ in range(dents)]
    for v in o.data.vertices:
        p=v.co.normalized(); k=1+.20*noise.noise(p*1.3+Vector((seed,0,0)))+.05*noise.noise(p*3+Vector((seed,5,0)))
        for d,w in D: q=(p-d).length/w; k+= -.075*(1-q*q)**1 if q<1 else .028*math.exp(-((q-1.08)/.16)**2)
        v.co=p*k*r
    o.scale=s; o.location=(x,y,r*s[2]*.72); return finish(o,c,0)
def moonrock(): boulder(.42,-.08,.18,3,"moon1",(1,.95,.88)); boulder(.21,.36,-.02,8,"moon2",(1,1,.8),3); boulder(.13,-.36,-.16,12,"moon1",(1,1,.8),2)
def shard(r,h,x,y,c,tip=0,turn=0,roll=0):
    def one():
        o=lathe([(r*.80,-.04),(r,h*.16),(r*.92,h*.74),(0,h)],c,seg=6,bend=False)
        for p in o.data.polygons: p.use_smooth=False
        b=o.modifiers.new("b","BEVEL"); b.width=.018; b.segments=2
    put(one,x,y,0,turn,1,tip,roll)
def crystal(): put(crystals,0,.12,0,0,.96)
def crystals():
    shard(.17,1.05,0,.04,"crystal",4,10); shard(.14,.78,.20,-.02,"crystal2",0,40,20); shard(.13,.70,-.20,.0,"crystal2",0,5,-20); shard(.11,.50,.06,-.22,"crystal",26,20); shard(.09,.42,-.16,-.20,"crystal",22,70,-22); shard(.08,.36,.34,-.16,"crystal",14,0,34)
    lathe([(.47,0),(.40,.05),(.24,.09),(0,.1)],"moon2",seg=40,wave=lambda a,t: 1+.07*math.sin(a*4))
def bubble(r,z,h):
    "Clear glass: you see it at its edges."
    o=lathe([(r*math.cos(a),h*math.sin(a)) for a in[i*math.pi/2/24 for i in range(25)]],"glass",z=z,bend=False); m=bpy.data.materials.new("clear"); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new
    out=N("ShaderNodeOutputMaterial"); mix=N("ShaderNodeMixShader"); clear=N("ShaderNodeBsdfTransparent"); add=N("ShaderNodeAddShader"); g=N("ShaderNodeBsdfGlossy"); e=N("ShaderNodeEmission"); w=N("ShaderNodeLayerWeight"); q=N("ShaderNodeMapRange")
    clear.inputs[0].default_value=(1,1,1,1); g.inputs["Roughness"].default_value=.12; g.inputs["Color"].default_value=(.8,.9,1,1); e.inputs[0].default_value=(*lin((.62,.80,1)),1); e.inputs[1].default_value=.30 if NIGHT else .55
    w.inputs[0].default_value=.38; q.inputs["From Min"].default_value=.05; q.inputs["From Max"].default_value=.95; q.inputs["To Min"].default_value=.10; q.inputs["To Max"].default_value=.72
    for a,b in((w.outputs["Facing"],q.inputs["Value"]),(q.outputs[0],mix.inputs[0]),(clear.outputs[0],mix.inputs[1]),(g.outputs[0],add.inputs[0]),(e.outputs[0],add.inputs[1]),(add.outputs[0],mix.inputs[2]),(mix.outputs[0],out.inputs[0])): t.links.new(a,b)
    o.data.materials.clear(); o.data.materials.append(m); o.visible_shadow=False; return o
def dome():
    "A garden under glass, with a way in."
    lathe([(1.14,-.02),(1.12,.10),(1.05,.17),(.98,.19),(.5,.19),(0,.19)],"hull",seg=96); lathe([(1.135,.055),(1.15,.07),(1.145,.10),(1.125,.115)],"coral",seg=96,bend=False); lathe([(.94,.18),(.92,.215),(.6,.23),(0,.24)],"grass",seg=64)
    put(oak,-.20,.22,.22,0,1.05); put(pine,.42,.30,.22,0,.72); put(lambda: tulip("coral",.24),.26,-.30,.22,20); put(lambda: tulip("lemon",.22),.44,-.16,.22,80); put(lambda: tulip("pink",.20),.10,-.46,.22,60); ball(.12,-.52,-.18,.28,"leaf"); cyl(.03,.34,-.10,-.38,.2,"navy",.005); ball(.06,-.10,-.38,.58,"cozy")
    R,Z,Hh=.98,.18,1.16; bubble(R,Z,Hh)
    for a in(30,90,150): t=math.radians(a); sweep([(R*1.006*math.cos(q)*math.cos(t),R*1.006*math.cos(q)*math.sin(t),Z+Hh*1.006*math.sin(q)) for q in[i*math.pi/16 for i in range(17)]],.024,"hull",n=3,seg=12,caps=False)
    ring(R*1.0,.035,0,0,Z+.01,"hull",axis="z"); ring(R*math.cos(.62)*1.008,.020,0,0,Z+Hh*math.sin(.62),"hull",axis="z"); cyl(.10,.07,0,0,Z+Hh-.02,"hull",.02); ball(.05,0,0,Z+Hh+.08,"beacon")
    def way():
        cut([(x,z) for x,z in arch(.33,24,.20)]+[(-.33,0),(.33,0)],.62,"hull",.05).location.y=-1.20; sweep([(x,-1.36,z) for x,z in [(.335,.03)]+arch(.335,12,.20)+[(-.335,.03)]],.028,"coral",n=3,seg=12)
        cut([(x,z) for x,z in arch(.21,20,.20)]+[(-.21,.04),(.21,.04)],.04,"cozy",.01).location.y=-1.51
    put(way,0,0,0,40)
    shine(-.05,-.15,.95,11,(1,.80,.50),.2); shine(1.0,-1.35,.30,2.5)
def rover_body():
    box(.54,.24,.075,0,0,.135,"hull",.03); box(.30,.20,.05,-.07,0,.205,"foil",.018); box(.13,.19,.13,.15,0,.205,"hull",.04); box(.02,.13,.06,.218,0,.235,"glass",.008)
    for x in(-.21,0,.21):
        for y in(-.165,.165): cyl(.088,.075,x,y,.088,"dark",.022,axis="y"); cyl(.046,.082,x,y,.088,"moon1",.008,axis="y")
        rod((x,-.15,.09),(x,.15,.09),.018,"moon3")
    rod((-.18,.05,.24),(-.18,.05,.47),.012,"hull"); o=lathe([(.0,0),(.05,.012),(.092,.05),(.085,.055),(.045,.022),(0,.014)],"hull",-.18,.05,.46,seg=32,bend=False); o.rotation_euler=(math.radians(28),math.radians(18),0); ball(.022,-.16,.03,.51,"beacon"); box(.018,.15,.035,.275,0,.14,"warm",.006)
def headed(f,i,s=1): put(f,0,0,0,90*i,s)
def dish():
    lathe([(.46,-.01),(.44,.05),(.36,.09),(0,.1)],"moon3",seg=48); cyl(.17,.46,0,0,.06,"hull",.03,r2=.11); ring(.135,.026,0,0,.40,"coral",axis="z"); box(.18,.05,.20,0,-.155,.10,"cozy",.015)
    def bowl():
        lathe([(.0,0),(.30,.05),(.62,.24),(.72,.36),(.735,.375),(.70,.375),(.58,.255),(.28,.085),(0,.045)],"hull",seg=80,n=6); ring(.72,.028,0,0,.37,"coral",axis="z")
        for a in(.5,2.6,4.7): rod((.56*math.cos(a),.56*math.sin(a),.24),(0,0,.62),.013,"hull")
        cyl(.05,.10,0,0,.62,"moon3",.012); ball(.045,0,0,.75,"beacon"); ball(.13,0,0,-.02,"moon2")
    put(bowl,0,0,.72,50,1,36,8)
def rocket_b():
    "Where the rocket stands on the moon, where there is no beach."
    slab(.98,.08,-.38,"moon3",.95); slab(.86,.26,-.36,"moon1",.83); cyl(.42,.1,0,0,-.1,"stone",.03)
    for x,y,r in((-.58,-.30,.12),(.56,.44,.09),(.46,-.56,.08)): lathe([(1.35*r,-.012),(1.16*r,.03),(r,.045),(.86*r,.025),(.72*r,.006),(0,.004)],"moon2",x,y,-.1,seg=48,colors=["moon3"],pick=lambda k,t: 1 if t>.66 else 0)
def crater():
    rng=random.Random(4)
    lathe([(1.08,0),(.96,.045),(.84,.15),(.74,.175),(.66,.13),(.56,.035),(.40,.015),(0,.012)],"moon1",seg=112,wave=lambda a,t: 1+.03*math.sin(a*3)+.02*math.sin(a*7+1),colors=["moon2","moon3"],pick=lambda k,t: 0 if t<.44 else 1 if t<.60 else 2)
    for x,y,r in((-.78,-.52,.09),(.88,-.30,.07),(.16,-.98,.06),(.14,.06,.08)): ball(r,x,y,.03,"moon1",(1.1,1,.75))
def globe():
    def ll(lon,lat): a,b=math.radians(lon),math.radians(lat); return Vector((math.cos(b)*math.cos(a),math.cos(b)*math.sin(a),math.sin(b)))
    lands=[[(-165,66),(-140,70),(-95,72),(-78,64),(-56,52),(-66,44),(-76,36),(-81,27),(-90,30),(-97,26),(-96,18),(-86,14),(-79,8),(-84,8),(-104,19),(-116,31),(-124,42),(-130,55),(-150,60)],
      [(-79,8),(-62,10),(-50,1),(-35,-6),(-39,-18),(-50,-28),(-62,-40),(-70,-54),(-74,-46),(-71,-28),(-76,-14),(-81,-4)],[(-50,60),(-42,60),(-22,70),(-20,80),(-55,82),(-66,77)],
      [(-16,14),(-10,30),(-5,36),(10,37),(32,31),(43,12),(51,11),(40,-4),(39,-18),(30,-32),(18,-34),(12,-16),(9,2),(-6,5)],[(-9,38),(-2,48),(8,56),(10,64),(28,71),(60,70),(60,45),(40,42),(26,37),(14,40),(2,41)]]
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=7,radius=1); o=bpy.context.object
    def inside(p,poly):
        lon,lat=p; odd=False
        for i in range(len(poly)):
            (x1,y1),(x2,y2)=poly[i],poly[i-1]
            if (y1>lat)!=(y2>lat) and lon<(x2-x1)*(lat-y1)/(y2-y1)+x1: odd=not odd
        return odd
    def dist(p,poly):
        lon,lat=p; k=max(.25,math.cos(math.radians(lat))); d=1e9
        for i in range(len(poly)):
            (x1,y1),(x2,y2)=poly[i],poly[i-1]; ax,ay,bx,by=(x1-lon)*k,y1-lat,(x2-lon)*k,y2-lat; vx,vy=bx-ax,by-ay; t=max(0,min(1,-(ax*vx+ay*vy)/(vx*vx+vy*vy+1e-9))); d=min(d,math.hypot(ax+vx*t,ay+vy*t))
        return -d if inside(p,poly) else d
    me=o.data; w=me.attributes.new("land","FLOAT","POINT"); w2=me.attributes.new("cold","FLOAT","POINT")
    for v in me.vertices:
        p=v.co.normalized(); lat=math.degrees(math.asin(p.z)); lon=math.degrees(math.atan2(p.y,p.x)); d=min(dist((lon,lat),q) for q in lands)+2.2*noise.noise(p*5)
        cold=max(lat-76,-68-lat)+4*noise.noise(p*3); w.data[v.index].value=-d; w2.data[v.index].value=cold; d=min(d,-cold); k=max(0,min(1,(1.6-d)/4)); v.co=p*(1+.045*k*k*(3-2*k))
    finish(o,"sea",0); m=mat("sea").copy(); o.data.materials.clear(); o.data.materials.append(m); t=m.node_tree; b=t.nodes["Principled BSDF"]; a=t.nodes.new("ShaderNodeAttribute"); a.attribute_name="land"; r=t.nodes.new("ShaderNodeValToRGB"); r.color_ramp.interpolation="LINEAR"; q=t.nodes.new("ShaderNodeMapRange"); q.inputs["From Min"].default_value=-20; q.inputs["From Max"].default_value=60
    e=r.color_ramp.elements; e[0].position=.246; e[0].color=(*lin(C["sea"]),1); e[1].position=.254; e[1].color=(*lin(C["landmass"]),1); a2=t.nodes.new("ShaderNodeAttribute"); a2.attribute_name="cold"; q2=t.nodes.new("ShaderNodeMapRange"); q2.inputs["From Min"].default_value=-.4; q2.inputs["From Max"].default_value=.4; x=t.nodes.new("ShaderNodeMix"); x.data_type="RGBA"; x.inputs[7].default_value=(*lin(C["snow"]),1); t.links.new(a2.outputs["Fac"],q2.inputs["Value"]); t.links.new(q2.outputs[0],x.inputs[0]); t.links.new(r.outputs[0],x.inputs[6])
    t.links.new(a.outputs["Fac"],q.inputs["Value"]); t.links.new(q.outputs[0],r.inputs[0]); t.links.new(x.outputs[2],b.inputs["Base Color"]); t.links.new(x.outputs[2],b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value=.42 if NIGHT else .10
    for lon,lat,n,s in((-58,22,4,1),(-118,-8,4,.9),(-40,-40,3,.9),(-30,46,3,.8),(-100,-48,3,.8)):
        for i in range(n): p=ll(lon+i*10-n*5,lat+(-1)**i*2.4)*1.05; z=ball(.125*s*(1.15 if i in(1,2) else .8),*p,"far",(1,1,.42)); z.rotation_mode="QUATERNION"; z.rotation_quaternion=p.to_track_quat("Z","Y")
def earth():
    "Our own, made of clay, with the Americas toward you."
    put(globe,0,0,.82,FACE-6,.84,-6,8)

# ---- September, Apple Orchard
def appletree():
    sweep([(0,0,-.01),(.02,0,.22),(0,0,.46)],[.085,.06,.055],"wood",seg=20)
    for x,y,z,r in((0,0,.76,.34),(-.21,-.05,.62,.23),(.22,-.07,.64,.23),(.02,-.20,.60,.21)): ball(r,x,y,z,"appleleaf",(1,1,.96))
    for x,y,z in((-.30,-.21,.66),(-.10,-.34,.84),(.12,-.40,.62),(.30,-.25,.76),(.05,-.29,1.0),(.41,-.10,.58),(-.12,-.36,.54),(.30,-.02,.98)): ball(.056,x,y,z,"apple")
def fruit(r,x,y,z): ball(r,x,y,z,"apple",(1,1,.92)); rod((x,y,z+r*.7),(x+r*.2,y,z+r*1.4),r*.12,"wood")
def scarecrow():
    "A sack, a hat, a good plaid shirt and a friend on his arm."
    lathe([(.43,0),(.36,.05),(.2,.08),(0,.09)],"dirt2",seg=40)
    def all_():
        cyl(.045,1.0,0,0,0,"wood",.01); rod((-.80,0,1.20),(.80,0,1.20),.038,"wood")
        lathe([(.26,.50),(.265,.56),(.235,.85),(.235,1.12),(.18,1.28),(.09,1.35),(0,1.36)],"coral",seg=48)
        for z in(.68,.88,1.08): ring(.243 if z>.8 else .25,.015,0,0,z,"icing",axis="z")
        for s in(-1,1):
            sweep([(s*.14,0,1.22),(s*.38,0,1.215),(s*.62,0,1.19)],[.115,.105,.12],"coral",seg=24)
            for x in(.32,.48): ring(.112,.013,s*x,0,1.21,"icing",axis="y").rotation_euler=(0,math.pi/2,0)
            for k in range(6): a=(k-2.5)*.28; rod((s*.62,0,1.19),(s*(.62+.22*math.cos(a)),-.03*(k%2),1.19+.20*math.sin(a)),.018,"hay")
            box(.10,.05,.52,s*.105,-.232,.62,"denim",.02); ball(.032,s*.105,-.262,1.10,"lemon")
        lathe([(.17,.18),(.22,.24),(.275,.42),(.27,.62),(.25,.66)],"denim",seg=40,wave=lambda a,t: 1+.03*math.sin(a*6)) ; box(.16,.05,.15,.03,-.262,.44,"lemon",.02)
        for k in range(12): a=k*math.pi/6; rod((.14*math.cos(a),.14*math.sin(a),.24),(.19*math.cos(a),.19*math.sin(a),.08),.020,"hay")
        ball(.215,0,0,1.53,"sack",(1,1,1.06)); ring(.155,.045,0,0,1.355,"sailsky",axis="z"); box(.11,.05,.20,.10,-.18,1.16,"sailsky",.02)
        o=lathe([(.46,1.63),(.47,1.655),(.30,1.70),(.215,1.72),(.20,1.84),(.13,1.98),(.04,2.05),(0,2.055)],"hay",seg=56,wave=lambda a,t: 1+(.04*math.sin(a*3) if t<.3 else 0)); ring(.212,.030,0,0,1.745,"coral",axis="z")
        for k in range(7): a=-math.pi/2+(k-3)*.36; rod((.19*math.cos(a),.19*math.sin(a),1.64),(.235*math.cos(a),.235*math.sin(a),1.50+.03*(k%2)),.017,"hay")
        def crow(): ball(.105,0,0,.12,"night",(1.35,.9,.95)); ball(.075,.115,0,.225,"night"); o=cyl(.030,.09,.20,0,.215,"honey",.005,r2=.004,axis="x"); ball(.014,.165,-.055,.245,"snow"); ball(.05,-.17,0,.12,"night",(1.9,.8,.5))
        put(crow,.44,0,1.31,200)
    put(all_,0,0,0,FACE-6,1.08); gourd(.20,.46,-.36,0); gourd(.14,.68,-.12,0)
def crate(x,y,z,turn=0,full=True):
    def one():
        box(.60,.44,.05,0,0,.02,"plank2",.01); box(.54,.38,.20,0,0,.05,"bark2",.01)
        for k in range(3): 
            for s in(-1,1): box(.62,.035,.095,0,s*.22,.03+k*.115,"plank3" if k%2 else "plank",.012); box(.035,.44,.095,s*.30,0,.03+k*.115,"plank3" if k%2 else "plank",.012)
        for a in(-1,1):
            for b in(-1,1): box(.055,.055,.36,a*.285,b*.205,.01,"plank2",.012)
        if full:
            rng=random.Random(int(x*100)+3)
            for i in range(5):
                for j in range(3): fruit(.077,-.21+i*.105,-.12+j*.12,.335+rng.uniform(-.015,.03)+(.03 if j==1 and 0<i<4 else 0))
    put(one,x,y,z,turn)
def crates(): crate(-.36,.06,0,6); crate(.36,.12,0,-7); crate(.02,.12,.36,3); [fruit(.078,x,y,.075) for x,y in((.05,-.42),(.24,-.34),(-.62,-.38))]
def hay():
    def bale(): 
        cyl(.46,.66,0,0,.46,"hay",.07,axis="y")
        for q in(.38,.29,.20,.11): ring(q,.014,0,-.335,.46,"hay2")
        for y in(-.18,.18): ring(.462,.014,0,y,.46,"hay2")
    put(bale,-.22,.18,0,24)
    def brick():
        box(.62,.40,.34,0,0,0,"hay",.05)
        for x in(-.16,.16): box(.025,.412,.352,x,0,-.006,"hay2",.006)
    put(brick,.56,-.10,0,-16); put(brick,.12,-.62,0,10,.86)
def tyre(r,w,x,y,hub="lemon"):
    cyl(r,w,x,y,r,"dark",w*.22,axis="y"); cyl(r*.56,w*1.06,x,y,r,hub,.012,axis="y"); cyl(r*.18,w*1.22,x,y,r,"icing",.01,axis="y"); n=14
    for i in range(n): a=i*2*math.pi/n; o=box(r*.16,w*1.02,r*.14,x+r*.985*math.cos(a),y,r+r*.985*math.sin(a)-r*.07,"dark",.008); o.rotation_euler[1]=-a
def tractor():
    def all_():
        box(.86,.40,.36,.34,0,.42,"coral",.09); box(.44,.52,.14,-.34,0,.44,"coral",.05); box(.05,.30,.24,.775,0,.48,"icing",.02)
        for k in range(3): box(.03,.26,.028,.80,0,.52+k*.065,"moon3",.006)
        for y in(-.11,.11): ball(.05,.79,y,.70,"warm",(.6,1,1))
        for s in(-1,1): tyre(.44,.22,-.36,s*.42); tyre(.25,.16,.58,s*.34); sweep([(-.80,s*.42,.74),(-.62,s*.42,.92),(-.36,s*.42,.97),(-.10,s*.42,.90)],.05,"coral",seg=14).scale=(1,1,1)
        for x in(-.62,-.06):
            for y in(-.24,.24): cyl(.026,.78,x,y,.56,"icing",.006)
        box(.80,.68,.07,-.34,0,1.32,"coral",.03); box(.26,.32,.09,-.42,0,.60,"dark",.03); box(.07,.32,.28,-.56,0,.62,"dark",.03); rod((-.06,0,.72),(-.18,0,.92),.018,"dark"); ring(.10,.018,-.19,0,.93,"dark",axis="z").rotation_euler[1]=math.radians(-32)
        cyl(.035,.42,.46,-.10,.76,"moon3",.008); cyl(.045,.10,.46,-.10,1.12,"moon3",.01)
    put(all_,0,0,0,-24)

# ---- October, Mushroom Wood
def dome_point(prof,t,a,out=0):
    P=soft([(r,0,h) for r,h in prof],8); i=min(len(P)-2,int(t*(len(P)-1))); p=P[i]; d=(P[i+1]-P[max(0,i-1)]).normalized(); n=Vector((d.z,0,-d.x)); 
    if n.x<0 and n.z<0: n=-n
    q=p+n*out; return Vector((q.x*math.cos(a),q.x*math.sin(a),q.z)),Vector((n.x*math.cos(a),n.x*math.sin(a),n.z))
def spots(prof,c,at):
    for t,a,r in at:
        p,n=dome_point(prof,t,a); o=ball(r,*p,c,(1,1,.30)); o.rotation_mode="QUATERNION"; o.rotation_quaternion=n.to_track_quat("Z","Y")
def cap_shape(r,h,z): return [(r*.96,z-.015),(r,z+.05*h),(r*.965,z+.25*h),(r*.80,z+.60*h),(r*.50,z+.88*h),(r*.2,z+.985*h),(0,z+h)]
def fungus(r,h,ch,cap="capred",dots="spot",stem="stemcream",seed=1,big=False):
    "A stem, a cap, and gills that glow a little at night."
    lathe([(r*.42,-.01),(r*.40,.06),(r*.27,h*.45),(r*.25,h*.8),(r*.30,h+.03)],stem,seg=40); prof=cap_shape(r,ch,h)
    lathe([(r*.24,h+.05),(r*.6,h+.005),(r*.90,h-.022),(r*.965,h-.012)],"gill",seg=64); lathe([(r*.97,h-.02)]+prof[1:],cap,seg=80); ring(r*.955,r*.05,0,0,h+.005,cap,axis="z")
    if dots:
        rng=random.Random(seed); at=[(.70,-1.9,.17),(.62,-.75,.19),(.60,.35,.16),(.62,1.6,.17),(.62,2.8,.18),(.95,-1.2,.15),(.34,-1.30,.13),(.34,-2.35,.14),(.30,-.25,.13),(.33,.95,.12),(.80,-3.0,.12)]
        spots(prof,dots,[(t,a+rng.uniform(-.12,.12),q*r) for t,a,q in at])
def shroom(): put(lambda: fungus(.45,.62,.42),-.12,.16,0,0,1,0,-3); put(lambda: fungus(.23,.28,.22,seed=4),.38,-.02,0,0,1,0,6)
def bell(r,h,ch,cap="tealcap",dots="tealspot"):
    lathe([(r*.36,-.01),(r*.30,.05),(r*.22,h*.5),(r*.24,h+.1)],"stemcream",seg=32); prof=[(r,h),(r*1.02,h+.04*ch),(r*.86,h+.26*ch),(r*.66,h+.56*ch),(r*.40,h+.84*ch),(r*.14,h+.98*ch),(0,h+ch)]
    lathe([(r*.2,h+.12),(r*.6,h+.05),(r*.98,h-.005)],"tealspot",seg=56); lathe(prof,cap,seg=72,wave=lambda a,t: 1+.02*math.sin(a*8)*(1-t)); spots(prof,dots,[(.22,-1.5,r*.13),(.24,-.5,r*.12),(.24,-2.5,r*.12),(.50,-1.0,r*.12),(.52,-2.1,r*.11),(.72,-1.5,r*.09),(.26,.5,r*.12),(.50,.2,r*.10)])
def shroom_b(): put(lambda: bell(.27,.62,.50),-.08,.06,0,0,1,0,-4); put(lambda: bell(.19,.36,.36),.26,-.10,0,0,1,0,7); put(lambda: bell(.13,.20,.24),-.22,-.28,0,0,1,0,-6)
def bigshroom():
    "Somebody lives in here."
    lathe([(1.02,0),(.95,.05),(.75,.09),(0,.1)],"moss",seg=64,wave=lambda a,t: 1+.05*math.sin(a*5)); z=.06; h=1.16; r=1.04
    lathe([(.68,0),(.66,.08),(.55,.45),(.49,.86),(.50,h+.08)],"stemcream",z=z,seg=64); prof=cap_shape(r,.90,h)
    o=lathe([(.44,h+.14),(.66,h+.03),(.92,h-.035),(1.0,h-.02)],"gill",z=z,seg=96); lathe([(r*.97,h-.03)]+prof[1:],"capred",z=z,seg=120); ring(r*.965,.055,0,0,z+h+.0,"capred",axis="z")
    for i in range(26): a=i*2*math.pi/26; rod((.48*math.cos(a),.48*math.sin(a),z+h+.085),(.94*math.cos(a),.94*math.sin(a),z+h-.045),.010,"stemcream")
    before=set(bpy.data.objects); spots(prof,"spot",[(.62,-1.95,.20),(.50,-.92,.23),(.62,.10,.18),(.60,1.3,.2),(.6,2.5,.2),(.92,-1.25,.17),(.28,-1.50,.13),(.26,-2.55,.14),(.24,-.32,.14),(.28,.6,.12),(.78,-3.0,.15),(.80,-.25,.13)])
    for o in set(bpy.data.objects)-before: o.location.z+=z
    def front_():
        cut([(-.17,0),(-.17,.32)]+[(-x,q) for x,q in arch(.17,14,.32)]+[(.17,0)],.10,"wood",.02).location.y=-.59; sweep([(-.195,-.635,.0),(-.195,-.625,.32)]+[(-x,-.62,q) for x,q in arch(.195,8,.32)][1:-1]+[(.195,-.625,.32),(.195,-.635,.0)],.034,"bark2",n=5,seg=14); ball(.026,.09,-.655,.26,"honey"); box(.42,.22,.05,0,-.74,-.01,"pebble",.02)
    put(front_,0,0,z+.02,22)
    def pane(): cyl(.115,.10,0,-.49,0,"warm",.01,axis="y"); ring(.125,.030,0,-.535,0,"bark2"); rod((-.11,-.545,0),(.11,-.545,0),.012,"bark2"); rod((0,-.545,-.11),(0,-.545,.11),.012,"bark2")
    put(pane,0,0,z+.60,70); put(pane,0,0,z+.56,-30,.92)
    put(lambda: fungus(.22,.26,.20,seed=3),.86,-.20,.04,0,1,0,6); put(lambda: bell(.13,.26,.26),-.72,-.46,.05,0,1,0,-5); put(lambda: bell(.09,.15,.18),-.54,-.68,.05)
    cyl(.022,.42,.62,-.62,.05,"wood",.005); ball(.066,.62,-.62,.52,"cozy")
    shine(.30,-.92,.62,5); shine(-.35,-.80,1.0,4); shine(.92,-.28,.95,3)
def hedgehog():
    def all_():
        melt([ball(.36,-.06,0,.30,"fawn",(1.18,.98,.82)),ball(.20,.30,0,.24,"fawn",(1.2,.9,.85)),ball(.09,.52,0,.22,"fawn",(1.1,.9,.9))],"fawn",.02,8); ball(.050,.625,0,.245,"dark"); rng=random.Random(3)
        for s in(-1,1): ball(.030,.475,s*.115,.335,"dark"); ball(.062,.24,s*.20,.46,"fawn",(.6,1,1.1))
        for x in(-.26,.22):
            for s in(-1,1): ball(.07,x,s*.18,.045,"fawn",(1.2,1,.7))
        ball(.375,-.12,0,.345,"spine",(1.12,1.02,.90))
        for i in range(190): # quills, all combed back
            q=(i+.5)/190; ph=math.acos(1-2*q); th=i*2.399963; n=Vector((math.cos(ph),math.sin(ph)*math.cos(th),math.sin(ph)*math.sin(th)))
            if n.z<-.32 or n.x>.66: continue
            p=Vector((-.12+n.x*.41,n.y*.375,.345+n.z*.33)); d=(n+Vector((-.55,0,.18))).normalized(); bpy.ops.mesh.primitive_cone_add(vertices=10,radius1=.042,radius2=.006,depth=.17,location=p+d*.055); o=bpy.context.object; o.rotation_mode="QUATERNION"; o.rotation_quaternion=d.to_track_quat("Z","Y"); finish(o,"spine" if i%4 else "bark",0)
        fruit(.085,-.14,-.04,.80)
    put(all_,0,0,0,-34,1.25)
def stump():
    n=8; o=lathe([(.60,-.02),(.53,.05),(.45,.16),(.42,.34),(.425,.48),(.41,.50)],"bark2",seg=96,wave=lambda a,t: 1+(.16*(1-t)**2+.025)*math.sin(a*7)); lathe([(.405,.485),(.40,.515),(.2,.52),(0,.52)],"hay",seg=72,wave=lambda a,t: 1+.02*math.sin(a*7))
    for q in(.31,.22,.13,.05): ring(q,.013,.02,0,.52,"plank",axis="z")
    for x,y,z,s in((.36,-.36,.16,.9),(.50,-.24,.06,.65)): put(lambda: fungus(.16,.16,.13,"honey",None),x,y,z,0,s,0,10)
    put(lambda: fungus(.17,.22,.15,seed=6),-.46,-.40,0,0,1,0,-5); sweep([(-.14,.08,.5),(-.13,.08,.64),(-.10,.07,.74)],.016,"stalk",seg=10)
    for s in(-1,1): leaf([(-.10,.07,.73),(-.10+s*.08,.05,.79),(-.10+s*.16,.03,.78)],[.012,.05,.004],"stalk",.3,.014)

# ---- November, Little Railway
def wheels(xs,r,y=.135,c="dark",hub="coral"):
    for x in xs:
        for s in(-1,1): cyl(r,.045,x,s*y,r,c,.010,axis="y"); cyl(r*.55,.052,x,s*y,r,hub,.006,axis="y")
def loco_body():
    "A tank engine, facing right."
    box(.80,.25,.055,0,0,.115,"navy",.018); cyl(.128,.44,.12,0,.285,"coral",.016,axis="x"); cyl(.134,.06,.355,0,.285,"navy",.016,axis="x"); cyl(.08,.03,.392,0,.285,"foil",.010,axis="x")
    for x in(-.03,.13,.265): ring(.129,.0085,x,0,.285,"foil",axis="y").rotation_euler=(0,math.pi/2,0)
    lathe([(.050,0),(.043,.10),(.045,.13),(.076,.18),(.082,.215),(.060,.216),(.040,.15),(0,.15)],"navy",.275,0,.385,seg=36,bend=False); ring(.080,.012,.275,0,.60,"foil",axis="z")
    lathe([(.060,0),(.058,.05),(.040,.088),(0,.10)],"foil",.09,0,.395,seg=32); cyl(.018,.07,-.02,0,.40,"foil",.004)
    box(.26,.27,.29,-.235,0,.16,"coral",.022); box(.33,.33,.05,-.235,0,.505,"navy",.022); box(.265,.225,.065,-.235,0,.445,"coral",.01)
    for s in(-1,1): box(.13,.02,.12,-.235,s*.135,.32,"glass",.012)
    box(.02,.16,.11,-.105,0,.40,"glass",.01); box(.02,.16,.12,-.368,0,.32,"glass",.01); wheels((-.26,-.05,.16),.088); wheels((.32,),.058)
    for s in(-1,1): box(.25,.016,.026,-.05,s*.168,.075,"foil",.006)
    for i in range(5): y=(i-2)*.052; rod((.40,y,.12),(.47,y*1.12,.025),.012,"foil")
    ball(.036,.375,0,.445,"warm",(.8,1,1))
def wagon_body():
    "A coach with its lamps on."
    box(.70,.25,.05,0,0,.105,"navy",.016); box(.66,.262,.15,0,0,.145,"coral",.022); box(.65,.252,.17,0,0,.285,"stemcream",.018)
    o=box(.72,.31,.085,0,0,.44,"navy",.04)
    for s in(-1,1):
        for x in(-.23,-.077,.077,.23): box(.10,.02,.105,x,s*.122,.310,"glass",.010)
        box(.62,.012,.016,0,s*.130,.215,"foil",.004)
    for s in(-1,1): box(.02,.11,.13,s*.322,0,.29,"glass",.01)
    wheels((-.22,.22),.072); rod((.32,0,.115),(.42,0,.115),.014,"dark")
def rails(x0,x1,y,z=.0,c="moon3"):
    n=int((x1-x0)/.16)
    for i in range(n+1): box(.07,.44,.028,x0+(x1-x0)*i/n,y,z,"bark2",.010)
    for s in(-1,1): box(x1-x0+.06,.034,.040,(x0+x1)/2,y+s*.135,z+.026,c,.010)
def station():
    "Tickets, a clock, and a roof to wait under."
    box(2.10,1.02,.16,0,.16,0,"stone",.04); box(2.10,.06,.03,0,-.31,.145,"lemon",.01); z=.15
    box(1.26,.62,.78,-.12,.30,z,"cream",.05); gable(1.48,.86,.46,-.12,.30,z+.76,"coral",.05,along="x"); box(.16,.16,.34,.28,.42,z+1.0,"stemcream",.025)
    box(.50,.70,1.14,-.12,.27,z,"stemcream",.05); gable(.66,.86,.40,-.12,.27,z+1.12,"coral",.045); f=.27-.35
    cyl(.165,.06,-.12,f-.01,z+.96,"honey",.015,axis="y"); cyl(.130,.075,-.12,f-.012,z+.96,"snow",.01,axis="y"); rod((-.12,f-.055,z+.96),(-.12,f-.055,z+1.05),.013,"dark"); rod((-.12,f-.055,z+.96),(-.055,f-.055,z+.96),.013,"dark")
    box(.24,.06,.46,-.12,f,z,"wood",.025)
    for x in(-.56,.32): window(x,-.02,z+.28,.20,.28)
    window(.52,.30,z+.28,.28,.28,side=True)
    # the long roof
    for x in(-.92,-.42,.18,.92): cyl(.032,.60,x,-.24,z,"navy",.006); ball(.045,x,-.24,z+.02,"navy",(1,1,.6))
    box(2.14,.44,.055,0,-.16,z+.60,"coral",.022).rotation_euler[0]=math.radians(9)
    for i in range(18): ball(.052,-1.0+i*.1176,-.375,z+.565,"icing" if i%2 else "coral",(1,.5,.9))
    box(.36,.13,.035,.62,.02,z+.14,"wood",.012); box(.36,.03,.14,.62,.09,z+.17,"wood",.012)
    for x in(.48,.76): box(.035,.12,.15,x,.02,z,"navy",.008)
    for x,y,w,h_,c in((-.74,.02,.20,.15,"denim"),(-.72,.02,.15,.11,"honey")): box(w,.13,h_,x,y,z+(0 if h_>.12 else .15),c,.025)
    cyl(.026,.86,.94,.40,z,"navy",.006); ball(.075,.94,.40,z+.90,"warm"); rails(-1.10,1.10,-.66)
    shine(-.45,-.20,.62,4); shine(.45,-.20,.62,4)

# ---- into the town's lists
WORLDS={f"ground-{k}":f for k,f in GROUNDS.items()}
WORLDS.update({"igloo":igloo,"penguin":penguin,"iceberg":iceberg,"lolly":lolly,"lolly-b":lolly_b,"gumdrop":gumdrop,"cane":cane,"gingerbread":gingerbread,"donut":donut,"bigduck":bigduck,"umbrella":umbrella,"paperboat":paperboat,"cherry":cherry,"tulips":tulips,"swan":swan,
  "puff":puff,"billow":billow,"aerostat":aerostat,"aerostat-b":aerostat_b,"aerostat-c":aerostat_c,"kite":kite,"palm":palm,"palm-b":palm_b,"sandcastle":sandcastle,"parasol":parasol,"surfboards":surfboards,"campfire":campfire,"tent":tent,"tent-b":tent_b,"canoe":canoe,
  "moonrock":moonrock,"crystal":crystal,"dome":dome,"dish":dish,"rocket-b":rocket_b,"crater":crater,"earth":earth,"appletree":appletree,"scarecrow":scarecrow,"crates":crates,"hay":hay,"tractor":tractor,"shroom":shroom,"shroom-b":shroom_b,"bigshroom":bigshroom,"hedgehog":hedgehog,"stump":stump,"station":station})
for i in range(4): WORLDS[f"rover{i}"]=(lambda i=i: headed(rover_body,i)); WORLDS[f"loco{i}"]=(lambda i=i: headed(loco_body,i)); WORLDS[f"wagon{i}"]=(lambda i=i: headed(wagon_body,i))
SPAN.update({k:1.9 for k in("lolly","lolly-b","gumdrop","cane","penguin","tulips","puff","moonrock","crystal","appletree","shroom","shroom-b","hedgehog","earth")}); SPAN.update({k:2.6 for k in("palm","palm-b")}); SPAN.update({k:3.6 for k in("gingerbread","bigduck","cherry","aerostat","aerostat-b","aerostat-c","dome","bigshroom","station")})
SPAN.update({f"{k}{i}":1.2 for k in("rover","loco","wagon") for i in range(4)}); LOW.update({f"{k}{i}":.15 for k in("rover","loco","wagon") for i in range(4)}); LOW.update({k:1.25 for k in("aerostat","aerostat-b","aerostat-c")})
PIECES.update({k:worldly(f) for k,f in WORLDS.items()})
SPAN.update({k:7.8 for k in WORLDS if k.startswith("ground")})
NOSNOW|=set(WORLDS)-{"ground-sweets"}
