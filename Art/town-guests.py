"""The guests that come to stay by the town, one every week (Sources/Guests.swift). make-town.py loads this file.
blender -b -P Art/make-town.py -- guest-narwhal guest-narwhal~n ...
Guests out at sea have their water line at height 0 and nothing below it. Guests in the sky hang around the middle of the picture.
Parts that move (guest-<id>-<part>) are drawn in the same frame as their guest, so they only have to be laid on top.
Art/guests.md says how each one moves."""
import random
from mathutils.bvhtree import BVHTree

# ---- tools: soft shapes, painted clay, strings of lights
INK=dict(ink=(.20,.16,.20), slateblue=(.47,.60,.80), belly=(.97,.95,.92), horn=(1,.86,.58), china=(.98,.95,.90), peri=(.58,.62,.93), sagey=(.52,.74,.55), sageyd=(.38,.60,.45),
  timber=(.70,.44,.28), timberd=(.52,.31,.20), sail=(.99,.95,.87), tabby=(.98,.66,.32), tabbyd=(.86,.44,.18), teal=(.24,.66,.66), teald=(.14,.48,.52), saucer=(.72,.72,.90), saucerd=(.52,.50,.76),
  llama0=(.97,.91,.82), llama1=(.80,.58,.40), llama2=(.52,.37,.31), shell=(.45,.62,.36), shelld=(.33,.49,.29), turt=(.56,.76,.48), palm=(.32,.66,.40), pinky=(1,.60,.68), pinkyd=(.95,.42,.55),
  drag=(.36,.76,.68), dragd=(.20,.56,.54), eleph=(.62,.66,.80), elephd=(.50,.54,.70), eleear=(.95,.72,.74), bot=(.62,.78,.86), botd=(.40,.54,.66), hull=(.20,.27,.44), funnel=(1,.36,.34),
  mintcar=(.62,.86,.78), waffle=(.93,.68,.40), track=(.36,.58,.92), busblue=(.34,.52,.88), leafy=(.45,.74,.40), duck=(1,.80,.26), duckd=(.97,.68,.16), beak=(1,.58,.24), broth=(.98,.72,.40), noodle=(1,.90,.62), smoke=(.90,.93,.98), sun=(1,.80,.36),
  lampy=(1,.90,.70), lred=(1,.42,.36), mustard=(1,.74,.32), ivory=(1,.90,.70), lit=(1,.99,.97))
SHINE=dict(horn=1.5, lampy=2.4, sun=2.6); SPARK=dict(lred=(1,.30,.16), lit=(1,.90,.74))
def dark(): return mat.__globals__["NIGHT"]
def ours(f):
    "Our colors are only there while one of ours is being made."
    def g():
        was=[(d,dict(d)) for d in(C,GLOW,FAIRY)]; C.update(INK); GLOW.update(SHINE); FAIRY.update(SPARK)
        try: f()
        finally:
            for d,old in was: d.clear(); d.update(old)
    return g
def curve(pts,k=8,closed=False):
    "A smooth way through all points. Points may carry thickness too."
    n=len(pts); out=[]; g=(lambda i: pts[i%n]) if closed else (lambda i: pts[max(0,min(n-1,i))])
    for i in range(n if closed else n-1):
        a,b,c,d=g(i-1),g(i),g(i+1),g(i+2)
        for j in range(k):
            t=j/k; out.append(tuple(.5*(2*q+(r-p)*t+(2*p-5*q+4*r-s)*t*t+(3*q-p-3*r+s)*t**3) for p,q,r,s in zip(a,b,c,d)))
    return out if closed else out+[tuple(pts[-1])]
def paintmat(glow=0,rough=.5):
    key=f"paint{glow}{rough}"
    if key not in mats:
        m=bpy.data.materials.new(key); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; a=t.nodes.new("ShaderNodeVertexColor"); a.layer_name="col"
        b.inputs["Roughness"].default_value=rough; b.inputs["Coat Weight"].default_value=.2; b.inputs["Coat Roughness"].default_value=.3
        t.links.new(a.outputs[0],b.inputs["Base Color"])
        if glow: t.links.new(a.outputs[0],b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value=glow
        mats[key]=m
    return mats[key]
def paint(o,f,glow=0,rough=.5):
    "Every spot gets the color f says for where it is."
    m=o.data; a=m.color_attributes.new("col","FLOAT_COLOR","POINT")
    for v in m.vertices: c=f(v.co); a.data[v.index].color=(*lin(C[c] if isinstance(c,str) else c),1)
    m.materials.clear(); m.materials.append(paintmat(glow,rough)); return o
def mix(a,b,t): t=max(0,min(1,t)); a=C[a] if isinstance(a,str) else a; b=C[b] if isinstance(b,str) else b; return tuple(p+(q-p)*t for p,q in zip(a,b))
def facepaint(o,f):
    "Whole faces, for stripes with a clean edge."
    names=[]; o.data.materials.clear(); m=o.matrix_world
    for q in o.data.polygons:
        c=f(q.center)
        if c not in names: names.append(c); o.data.materials.append(mat(c))
        q.material_index=names.index(c)
    return o
def step(x,at,soft=.02): return max(0,min(1,(x-at)/soft+.5))
def made(v,f,c,b=0):
    m=bpy.data.meshes.new("m"); m.from_pydata([tuple(p) for p in v],[],f); m.update(); o=bpy.data.objects.new("m",m); bpy.context.collection.objects.link(o); return finish(o,c,b)
def loft(pts,c,k=8,n=48,caps=True,col=None,glow=0):
    "A soft limb through points (x,y,z,r) or (x,y,z,wide,high)."
    P=curve([p if len(p)==5 else (*p,p[3]) for p in pts],k); T=[(Vector(P[min(i+1,len(P)-1)][:3])-Vector(P[max(i-1,0)][:3])).normalized() for i in range(len(P))]
    s=Vector((0,0,1)).cross(T[0]); s=s if s.length>.05 else Vector((0,1,0)); R=[]
    for p,t in zip(P,T):
        s=(s-t*t.dot(s)).normalized(); u=t.cross(s); R.append((Vector(p[:3]),t,s.copy(),u,max(.002,p[3]),max(.002,p[4])))
    if caps:
        def cap(q,sign): p,t,s,u,a,b=q; return [(p+t*sign*min(a,b)*math.sin(w),t,s,u,a*math.cos(w),b*math.cos(w)) for w in(.35,.7,1.0,1.25,1.45,1.56)]
        R=cap(R[0],-1)[::-1]+R+cap(R[-1],1)
    v=[];f=[]
    for p,t,s,u,a,b in R: v+=[p+s*a*math.cos(2*math.pi*j/n)+u*b*math.sin(2*math.pi*j/n) for j in range(n)]
    for i in range(len(R)-1): f+=[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for j in range(n)]
    if caps: f+=[tuple(range(n))[::-1],tuple(range((len(R)-1)*n,len(R)*n))]
    o=made(v,f,c if isinstance(c,str) else "snow")
    if col:
        a=o.data.color_attributes.new("col","FLOAT_COLOR","POINT")
        for i in range(len(R)):
            for j in range(n): q=col(i/(len(R)-1),2*math.pi*j/n); a.data[i*n+j].color=(*lin(C[q] if isinstance(q,str) else q),1)
        o.data.materials.clear(); o.data.materials.append(paintmat(glow))
    return o
def lathe(p,c,x=0,y=0,z=0,b=.02,n=96,smooth=0):
    "A profile (r,z) turned round."
    if smooth: p=curve(p,smooth)
    v=[];f=[]; m=len(p)
    for r,h in p: v+=[(max(r,.0005)*math.cos(2*math.pi*j/n),max(r,.0005)*math.sin(2*math.pi*j/n),h) for j in range(n)]
    for i in range(m-1): f+=[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for j in range(n)]
    f+=[tuple(range(n))[::-1],tuple(range((m-1)*n,m*n))]
    o=made(v,f,c,0 if smooth else b); o.location=(x,y,z); return o
def sheet(f,c,nu=24,nv=16,th=.03,col=None,b=0,glow=0):
    "Cloth: f(u,v) says where."
    o=made([f(i/nu,j/nv) for j in range(nv+1) for i in range(nu+1)],[(j*(nu+1)+i,j*(nu+1)+i+1,(j+1)*(nu+1)+i+1,(j+1)*(nu+1)+i) for j in range(nv) for i in range(nu)],c)
    if col:
        a=o.data.color_attributes.new("col","FLOAT_COLOR","POINT")
        for j in range(nv+1):
            for i in range(nu+1): q=col(i/nu,j/nv); a.data[j*(nu+1)+i].color=(*lin(C[q] if isinstance(q,str) else q),1)
        o.data.materials.clear(); o.data.materials.append(paintmat(glow))
    q=o.modifiers.new("t","SOLIDIFY"); q.thickness=th; q.offset=0; return o
def flat(pts,th,c,b=.02,smooth=0):
    "An outline (x,z) cut out of a slab that stands facing you."
    if smooth: pts=curve(pts,smooth,True)
    n=len(pts); return made([(x,-th/2,z) for x,z in pts]+[(x,th/2,z) for x,z in pts],[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)],c,b)
def place(f,x=0,y=0,z=0,rot=0,s=1,pitch=0,roll=0):
    before=set(bpy.data.objects); f(); e=bpy.data.objects.new("e",None); bpy.context.collection.objects.link(e)
    for o in bpy.data.objects:
        if o not in before and o!=e and o.parent is None: o.parent=e
    e.location=(x,y,z); e.rotation_euler=(math.radians(roll),math.radians(pitch),math.radians(rot)); e.scale=(s,)*3; return e
def mold(f,c,v=.02,s=8):
    "Presses everything f makes into one piece of clay."
    before=set(bpy.data.objects); f(); new=[o for o in bpy.data.objects if o not in before]; bpy.ops.object.select_all(action="DESELECT")
    for o in new: o.select_set(True)
    bpy.context.view_layer.objects.active=new[0]; bpy.ops.object.convert(target="MESH"); bpy.ops.object.join(); o=bpy.context.object; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    o.data.materials.clear(); m=o.modifiers.new("r","REMESH"); m.mode="VOXEL"; m.voxel_size=v; m=o.modifiers.new("s","SMOOTH"); m.factor=.5; m.iterations=s
    bpy.ops.object.convert(target="MESH"); o=bpy.context.object
    for q in list(o.data.color_attributes): o.data.color_attributes.remove(q)
    return finish(o,c,0)
def over(o,x,y,up=.0,default=0):
    "How high o is at this spot, from above."
    t=BVHTree.FromPolygons([o.matrix_world@v.co for v in o.data.vertices],[p.vertices for p in o.data.polygons]); return lambda x,y,up=0: ((lambda h: (x,y,(h[0].z if h[0] else default)+up))(t.ray_cast(Vector((x,y,9)),Vector((0,0,-1)))))
def eye(x,y,z,r=.05): ball(r,x,y,z,"ink"); ball(r*.34,x+r*.15,y-r*.72,z+r*.52,"snow")
def shut(x,y,z,w=.07,rot=0): place(lambda: tube([(-w,0,.02),(-w*.5,-.01,-.02),(w*.5,-.01,-.02),(w,0,.02)],.016,"ink"),x,y,z,rot)
def cord(pts,n,size=.042,c="navy",r=.011,cols=("l0","l1","l2","l3"),ends=False,drop=0):
    "A string of lights along a smooth way."
    P=curve(pts,10); L=[0]
    for a,b in zip(P,P[1:]): L.append(L[-1]+(Vector(b)-Vector(a)).length)
    if r: tube(P[::3]+[P[-1]],r,c)
    for i in range(n):
        w=L[-1]*((i/(n-1)) if ends else (i+.5)/n); j=next(q for q in range(1,len(L)) if L[q]>=w-1e-6); t=(w-L[j-1])/((L[j]-L[j-1]) or 1); p=Vector(P[j-1]).lerp(Vector(P[j]),t); ball(size,p.x,p.y,p.z-drop,cols[i%len(cols)])
def swag(a,b,sag,n,size=.042,**k): a,b=Vector(a),Vector(b); cord([tuple(a.lerp(b,t)-Vector((0,0,sag*4*t*(1-t)))) for t in(0,.25,.5,.75,1)],n,size,**k)
def sheer(name,rgb,alpha,glow=0,edge=0,shine=False):
    "See-through. edge makes the rim fuller."
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; out=t.nodes["Material Output"]
    b.inputs["Base Color"].default_value=(*lin(rgb),1); b.inputs["Roughness"].default_value=.3
    if glow: b.inputs["Emission Color"].default_value=(*lin(rgb),1); b.inputs["Emission Strength"].default_value=glow
    if callable(alpha): t.links.new(alpha(t),b.inputs["Alpha"])
    elif edge:
        w=t.nodes.new("ShaderNodeLayerWeight"); w.inputs[0].default_value=.5; p=t.nodes.new("ShaderNodeMath"); p.operation="POWER"; p.inputs[1].default_value=3; q=t.nodes.new("ShaderNodeMath"); q.operation="MULTIPLY_ADD"; q.inputs[1].default_value=edge; q.inputs[2].default_value=alpha
        t.links.new(w.outputs["Facing"],p.inputs[0]); t.links.new(p.outputs[0],q.inputs[0]); t.links.new(q.outputs[0],b.inputs["Alpha"])
    else: b.inputs["Alpha"].default_value=alpha
    if shine:
        g=t.nodes.new("ShaderNodeBsdfGlossy"); g.inputs["Roughness"].default_value=.08; f=t.nodes.new("ShaderNodeFresnel"); f.inputs[0].default_value=1.35; x=t.nodes.new("ShaderNodeMixShader")
        t.links.new(f.outputs[0],x.inputs[0]); t.links.new(b.outputs[0],x.inputs[1]); t.links.new(g.outputs[0],x.inputs[2]); t.links.new(x.outputs[0],out.inputs[0])
    return m
def dress(o,m): o.data.materials.clear(); o.data.materials.append(m); return o
def inside(o,rgb,glow):
    "Only the far side of a bowl or ball can be seen, so there is always something behind what is in it."
    m=bpy.data.materials.new("inside"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; out=t.nodes["Material Output"]
    b.inputs["Base Color"].default_value=(*lin(rgb),1); b.inputs["Roughness"].default_value=.9; b.inputs["Specular IOR Level"].default_value=0; b.inputs["Emission Color"].default_value=(*lin(rgb),1); b.inputs["Emission Strength"].default_value=glow
    g=t.nodes.new("ShaderNodeNewGeometry"); x=t.nodes.new("ShaderNodeMixShader"); q=t.nodes.new("ShaderNodeBsdfTransparent")
    t.links.new(g.outputs["Backfacing"],x.inputs[0]); t.links.new(q.outputs[0],x.inputs[1]); t.links.new(b.outputs[0],x.inputs[2]); t.links.new(x.outputs[0],out.inputs[0]); return dress(o,m)
def water():
    "Hides everything below the water line."
    bpy.ops.mesh.primitive_plane_add(size=30); o=bpy.context.object; o.is_holdout=True; o.visible_shadow=False; o.visible_diffuse=False; o.visible_glossy=False
def hull(st,col,k=18,deck="wood",lip=.05):
    "A ship's hull from stations (x, half width, top). col(t) is its color from the rail (0) down to just above the water (1)."
    S=curve(st,k); m=30; v=[]; f=[]; tint=[]
    for x,w,top in S:
        w=max(w,.01); iw=max(w-lip,.004); hs=[(top+(.075-top)*j/m,col(j/m)) for j in range(m+1)]+[(.06,col(2)),(0,col(2)),(-.35,col(2))]; side=[(w*(1-.30*((top-h)/(top+.35))**3),h) for h,_ in hs]; q=[c for _,c in hs]
        v+=[(x,-iw,top-.09),(x,-iw,top)]+[(x,-a,b) for a,b in side]+[(x,a,b) for a,b in side[::-1]]+[(x,iw,top),(x,iw,top-.09)]; tint+=[deck,deck]+q+q[::-1]+[deck,deck]
    n=2*len(hs)+4
    for i in range(len(S)-1): f+=[(i*n+j,(i+1)*n+j,(i+1)*n+(j+1)%n,i*n+(j+1)%n) for j in range(n)]
    f+=[tuple(range(n))[::-1],tuple(range((len(S)-1)*n,len(S)*n))]
    o=made(v,f,"wood"); a=o.data.color_attributes.new("col","FLOAT_COLOR","POINT")
    for i,c in enumerate(tint): a.data[i].color=(*lin(C[c]),1)
    dress(o,paintmat())
    for s in(-1,1): tube([(x,s*(w-lip/2),t) for x,w,t in S[::9]+[S[-1]]],lip*.62,"mustard")
    return o
def bird(c="bluebell",b="honey",belly="snow"):
    "Sits, looking to +x."
    ball(.12,0,0,.11,c,(1.2,.95,.95)); ball(.085,.1,0,.235,c); ball(.085,.04,-.03,.095,belly,(1.1,.9,.9)); cyl(.028,.07,.2,0,.23,b,.004,r2=.004,axis="x").rotation_euler=(0,math.pi/2,0); loft([(-.1,0,.12,.05,.02),(-.24,0,.16,.045,.015)],c); ball(.017,.145,-.065,.255,"ink")

# ---- on the grass
def minihouse(w,h,roof,x,y,z,rot=0):
    def f(): box(w,w*.9,h,c="cream",b=.02); gable(w*1.28,w*1.12,w*.55,z=h-.01,c=roof,b=.02); window(0,-w*.45,h*.32,w*.34,h*.42); window(w*.5,0,h*.32,w*.34,h*.42,side=True)
    place(f,x,y,z,rot)
def snowglobe():
    "A tiny town in a ball of glass, with snow in the air."
    lathe([(0,0),(1.0,0),(1.05,.07),(1.0,.2),(.86,.3),(.84,.46),(0,.46)],"coral",b=.04); ring(.85,.055,z=.45,c="mustard",axis="z")
    for i in range(18): a=i*2*math.pi/18; ball(.05,1.0*math.cos(a),1.0*math.sin(a),.2,"lampy")
    z=1.38; n=dark(); inside(ball(.985,0,0,z),(.30,.40,.66) if n else (.70,.87,.98),.35 if n else .32)
    lathe([(0,1.0),(.3,.99),(.62,.93),(.84,.86),(.83,.80),(.6,.58),(0,.44)],"snow",smooth=6)
    minihouse(.34,.32,"coral",-.30,.05,.95); minihouse(.28,.24,"bluebell",.18,-.38,.93); minihouse(.28,.42,"honey",.25,.25,.95)
    for x,y,s in((-.62,-.28,.62),(-.12,.5,.8),(.58,.0,.66),(-.2,-.62,.45)):
        place(lambda:[cyl(.05,.2,0,0,0,"wood",.01)]+[cyl(.30-.08*k,.40,0,0,.14+.25*k,"leaf",.02,r2=.02) for k in range(3)]+[ball(.07,0,0,.98,"snow")],x,y,.88,s=s)
    l=bpy.data.lights.new("in","POINT"); l.energy=6 if n else 13; l.color=(1,.8,.55) if n else (1,.97,.92); l.shadow_soft_size=.25; o=bpy.data.objects.new("in",l); bpy.context.collection.objects.link(o); o.location=(.25,-.42,2.05)
    random.seed(4)
    for i in range(46):
        a=random.random()*6.283; r=.86*math.sqrt(random.random()); h=random.uniform(1.35,2.25)
        if r*r+(h-z)**2<.80: ball(random.choice((.022,.028,.034)),r*math.cos(a),r*math.sin(a),h,"snow")
    dress(ball(1.0,0,0,z),sheer("shell",(.92,.97,1),.03,edge=.55,shine=True))
def teapot():
    "Someone lives in it. The spout is the chimney."
    lathe([(0,0),(1.02,0),(1.22,.05),(1.26,.11),(1.14,.12),(.6,.08),(0,.08)],"china",b=.02); ring(1.22,.035,z=.10,c="bluebell",axis="z")
    o=lathe([(.0,.08),(.5,.08),(.80,.24),(.96,.58),(.94,.92),(.72,1.24),(.46,1.36),(.0,1.38)],"china",smooth=40,n=360)
    def dots(p):
        a=math.atan2(p.y,p.x); best=min(math.hypot(((a-(i+.5*q)*math.pi/7+math.pi)%(math.pi*2)-math.pi)*.95,p.z-h) for q,h in((0,1.0),(1,.80)) for i in range(14)); return mix("bluebell","china",step(best,.062,.02))
    paint(o,dots)
    lathe([(0,1.33),(.50,1.33),(.50,1.40),(.36,1.52),(0,1.58)],"bluebell",b=.03); ball(.12,0,0,1.66,"honey")
    loft([(.70,0,.42,.24),(1.05,0,.58,.19),(1.28,0,.98,.14),(1.46,0,1.38,.13)],"china"); place(lambda: lathe([(0,0),(.17,0),(.17,.09),(0,.09)],"bluebell",b=.02),1.44,0,1.36,pitch=22)
    tube([(-.82,0,1.12),(-1.25,0,1.24),(-1.48,0,.92),(-1.28,0,.52),(-.88,0,.44)],.09,"bluebell")
    for x,y,z,r in((1.56,0,1.66,.13),(1.74,.04,1.86,.17),(1.62,.02,2.10,.21)): ball(r,x,y,z,"smoke")
    def door(): arch=lambda w,h: [(-w,0),(w,0)]+[(w*math.cos(t*math.pi/14),h+w*math.sin(t*math.pi/14)) for t in range(15)]; flat(arch(.19,.34),.34,"honey",.03).location=(0,-.88,.08); flat(arch(.13,.33),.05,"wood",.015).location=(0,-1.055,.09); ball(.022,.07,-1.09,.3,"honey"); box(.4,.2,.05,0,-1.12,.06,"stone",.02)
    place(door,rot=8)
    for r in(62,): place(lambda:(cyl(.17,.08,0,-.92,.56,"glass",.01,axis="y"),ring(.17,.035,0,-.955,.56,"honey"),box(.03,.03,.32,0,-.97,.40,"honey",.005),box(.32,.03,.03,0,-.97,.545,"honey",.005)),rot=r)
def dino():
    "The plates on its back are lanterns when it gets dark. Never seen without a snack."
    def f():
        loft([(-1.45,0,.30,.05),(-1.1,0,.34,.12),(-.6,0,.55,.30),(-.1,0,.70,.45),(.32,0,.78,.38),(.60,0,1.12,.22),(.74,0,1.55,.155),(.82,0,1.88,.15)],"sagey",k=10)
        loft([(.76,0,1.98,.19),(1.0,0,1.96,.17),(1.18,0,1.90,.12)],"sagey")
        for x,y in((-.38,-.26),(-.38,.26),(.24,-.25),(.24,.25)): loft([(x,y,.55,.19),(x,y,.25,.15),(x+.02,y,.09,.16)],"sagey")
    o=mold(f,"sagey",.022,8)
    spots=[(-.55,-.30,.75,.10),(-.25,-.42,.92,.12),(.12,-.40,.95,.09),(-.02,-.44,.70,.07),(-.85,-.2,.52,.07),(.62,-.2,1.25,.07),(.40,-.33,.95,.06)]
    def c(p):
        q=C["sagey"]
        if p.x>.4 and .62<p.z<1.72: q=mix(q,"belly",.8*step(p.x-(.60+.30*max(0,p.z-.9)-.20*max(0,.9-p.z)),.05,.05)*step(p.z,.70,.12)*step(1.66-p.z,.0,.12))
        if p.z<.14: q=mix(q,"belly",.8*step(p.z,.02,.02)*max([step(-math.dist((p.x,p.y,p.z),(x+.19+.0*a,y+.10*a,.05)),-.055,.02) for x,y in((-.38,-.26),(-.38,.26),(.24,-.25),(.24,.25)) for a in(-1,0,1)]+[0]))
        for x,y,z,r in spots: q=mix(q,"sageyd",step(-math.dist(p,(x,y,z)),-r*1.15,.03)*.8)
        return q
    paint(o,c)
    for x,z,r,t in((-1.02,.56,.10,-24),(-.72,.83,.15,-34),(-.36,1.10,.20,-22),(.05,1.20,.21,6),(.40,1.32,.17,40),(.56,1.64,.12,66)):
        place(lambda: cyl(r,.085,0,0,0,"sun",.035,axis="y"),x,0,z,pitch=t)
    eye(.98,-.155,2.05,.042); eye(1.06,.13,2.05,.042)
    rod((1.16,-.1,1.86),(1.40,-.22,1.92),.018,"timberd")
    for x,y,z,r in((1.40,-.22,1.98,.10),(1.50,-.26,1.88,.085),(1.33,-.2,1.86,.07)): ball(r,x,y,z,"leafy",(1,1,.8))
def bigcat():
    "Asleep, with the fairy lights it was playing with. A bird found a warm spot."
    def f():
        loft([(.86,-.22,.40,.36),(.74,.16,.52,.52),(.20,.42,.58,.58),(-.38,.32,.52,.52),(-.66,-.02,.42,.42)],"tabby",k=10)
        ball(.50,.62,-.12,.38,"tabby",(1,1,.8)); ball(.43,-.56,-.46,.46,"tabby",(1.12,.95,.88))
        for s in(-1,1): loft([(-.56+s*.27,-.42,.72,.15),(-.56+s*.33,-.42,.94,.035)],"tabby")
        loft([(1.02,-.30,.28,.17),(.92,-.72,.18,.15),(.50,-.98,.15,.145),(.02,-1.02,.15,.14),(-.28,-.98,.16,.12)],"tabby",k=10)
        loft([(-.20,-.55,.14,.13),(-.02,-.74,.12,.12)],"tabby")
    o=mold(f,"tabby",.022,7)
    def c(p):
        q=C["tabby"]; tail=p.y<-.70 or (p.x>.84 and p.y<-.45 and p.z<.42)
        if tail and p.x>-.2:
            q=mix(q,"tabbyd",step(math.sin((math.atan2(p.y+.35,p.x-.35))*13),.25,.3)); return mix(q,"belly",step(-p.x,-.06,.06)) if p.y<-.80 else q
        if math.dist(p,(-.56,-.46,.46))<.60 and p.y<.02 and p.x<-.02:
            if p.z>.60 and p.y<-.2: q=mix(q,"tabbyd",step(math.cos((p.x+.56)*36),.35,.3)*step(.22-abs(p.x+.56),.02,.05)*step(p.z,.68,.05))
            return mix(q,"belly",step(-math.dist((p.x,p.y,p.z),(-.56,-.86,.30)),-.24,.05))
        a=math.atan2(p.y+.2,p.x-.05); return mix(q,"tabbyd",step(math.sin(a*11+.6*math.sin(p.z*6)),.45,.35)*step(p.z,.46,.12))
    paint(o,c); h=over(o,0,0)
    for s in(-1,1): place(lambda: tube([(-.075,0,.012),(-.04,-.012,-.03),(.04,-.012,-.03),(.075,0,.012)],.017,"ink"),-.56+s*.20,-.868+.03*0,.50); place(lambda: loft([(0,-.05,-.06,.075,.02),(0,-.03,.08,.02,.01)],"rose"),-.56+s*.29,-.50,.80)
    ball(.04,-.56,-.90,.40,"rose",(1.25,.7,.8))
    cord([h(x,y,.03) for x,y in((1.12,-.05),(.98,.10),(.80,-.02),(.62,-.18),(.42,.0),(.24,.22),(.02,.10),(-.14,-.02),(-.2,.25),(-.30,.5))],13,.05,c="sageyd",r=.014)
    x,y,z=h(.42,.50); place(bird,x,y,z-.02,-75,1.25)
def llama(c,b1,b2,s=1,bell=True):
    def f():
        ball(.30,0,0,.72,c,(1.45,.95,.95)); ball(.22,-.30,0,.76,c)
        loft([(.26,0,.78,.21),(.40,0,1.05,.145),(.44,0,1.30,.13)],c); loft([(.42,0,1.40,.155),(.56,0,1.38,.12),(.66,0,1.35,.09)],c)
        for x,y in((-.28,-.14),(-.28,.14),(.24,-.14),(.24,.14)): loft([(x,y,.55,.12),(x,y,.3,.085),(x,y,.08,.085)],c)
        for y in(-.08,.08): loft([(.38,y,1.52,.05),(.36,y*1.3,1.70,.022)],c)
        ball(.10,-.52,0,.88,c,(1,1,1.2))
    mold(f,c,.02,6)
    sheet(lambda u,v:(-.27+.46*u,.325*math.cos(math.pi*(-.10+1.2*v)),.73+.325*math.sin(math.pi*(-.10+1.2*v))),"coral",24,40,.03,col=lambda u,v: b2 if min(v,1-v)<.10 or abs(u-.5)<.10 else "snow" if .18<abs(u-.5)<.26 else b1)
    for sy in(-1,1):
        for i in range(4): ball(.035,-.25+.14*i,sy*.315,.60,b2)
    ball(.115,.37,0,1.56,c); eye(.55,-.115,1.43,.028); eye(.57,.105,1.43,.028); ball(.03,.745,0,1.385,"ink",(.6,1.2,.8))
    ring(.155,.028,.40,0,1.13,b1,axis="z")
    ball(.055,.56,-.03,1.06,"sun")
def llamas():
    "Best blankets on. The small one looks the other way."
    at=lambda right,near: (right*.866+near*.5,right*.5-near*.866)
    x,y=at(-.72,-.45); place(lambda: llama("llama0","coral","honey"),x,y,0,-6,1.16); x,y=at(.66,-.12); place(lambda: llama("llama1","bluebell","honey"),x,y,0,-34,1.08); x,y=at(.0,.86); place(lambda: llama("llama2","mint","coral"),x,y,0,-150,.70)

# ---- out at sea. The water line is height 0.
def narwhal():
    "Somebody threw a ring, and it was a good throw."
    place(whaleofit,-.22,-.05); water()
def whaleofit():
    def f():
        loft([(-1.32,0,.34,.09),(-1.12,0,.10,.15),(-.80,0,-.04,.30),(-.30,0,.02,.50),(.25,0,.10,.58),(.68,0,.20,.50),(.88,0,.24,.38)],"slateblue",k=10)
        for t in(-1,1): loft([(-1.30,t*.02,.36,.09,.05),(-1.42,t*.24,.52,.13,.05),(-1.50,t*.46,.58,.05,.03)],"slateblue")
        loft([(.30,-.50,.02,.14,.05),(.20,-.78,.06,.13,.05),(.08,-.95,.10,.05,.03)],"slateblue")
    o=mold(f,"slateblue",.02,8); random.seed(7); spots=[(random.uniform(-.9,.75),random.uniform(-.45,.3),random.uniform(.03,.055)) for _ in range(26)]
    def c(p):
        q=mix("slateblue","belly",step(.13+.10*p.x+.16*step(p.x,.80,.5)-p.z,0,.07) if p.x>-1.0 and p.y>-.60 else 0)
        if p.z>.34 and p.x>-1.0:
            for x,y,r in spots: q=mix(q,(.33,.45,.66),step(-math.hypot(p.x-x,p.y-y),-r,.02)*.7)
        return q
    paint(o,c); eye(.93,-.36,.36,.05); a=Vector((1.12,0,.48)); d=Vector((.80,0,.52)).normalized(); L=1.34
    def horn(u,w): return mix("horn",(.90,.66,.36),step(math.sin(w-u*30),.55,.5)*.8)
    pts=[(*(a+d*L*t),.085*(1-t)+.014) for t in(0,.2,.4,.6,.8,1)]; loft(pts,"horn",k=16,n=32,col=horn,glow=.9 if dark() else 0)
    q=a+d*.36; r=ring(.21,.072,0,0,0,"snow",axis="z"); bpy.ops.object.transform_apply(location=False,rotation=True,scale=False); paint(r,lambda p: "coral" if math.sin(2*math.atan2(p.y,p.x)+.6)>0 else "snow"); r.location=(q.x-.03,0,q.z-.125); r.rotation_euler=(0,math.radians(32),0)
def pirate():
    "Its flag looks a little like Pip."
    st=[(-1.32,.36,.80),(-1.05,.44,.70),(-.5,.48,.48),(.2,.46,.42),(.75,.34,.48),(1.12,.14,.60),(1.28,.03,.68)]
    hull(st,lambda t: "coral" if .52<t<.76 else "timber")
    box(.52,.74,.30,-1.03,0,.60,"timber",.05); box(.60,.84,.07,-1.03,0,.88,"mustard",.03)
    for x in(-1.16,-.90): window(x,-.375,.67,.15,.16)
    for x in(-.52,-.16,.20,.54): w=.47 if x<.3 else .40; cyl(.062,.06,x,-w,.37 if x>.4 else .36,"honey",.01,axis="y"); cyl(.042,.07,x,-w,.37 if x>.4 else .36,"lampy" if dark() else "ink",.005,axis="y")
    def rig(x,h,sails):
        cyl(.045,h,x,0,.3,"timberd",.01,r2=.035)
        for z0,z1,w,bulge in sails:
            def cloth():
                sheet(lambda u,v:(.06+bulge*math.sin(math.pi*u)*math.sin(math.pi*(.12+.8*v)),(u-.5)*w*(1.06-.14*v),z0+(z1-z0)*v+.05*math.sin(math.pi*u)*(1-v)),"sail",40,20,.03,col=lambda u,v:"coral" if int(u*5)%2 else "sail"); rod((.03,-w*.50,z1+.01),(.03,w*.50,z1+.01),.03,"timberd")
            place(cloth,x,0,0,-34)
    rig(-.22,2.42,[(.72,1.42,1.16,.24),(1.50,2.02,.86,.18)]); rig(.58,1.72,[(.70,1.32,.86,.20)])
    rod((1.16,0,.62),(1.62,0,.86),.035,"timberd"); cyl(.02,.22,-1.26,-.0,.94,"honey",.004); ball(.085,-1.26,0,1.20,"lampy"); cyl(.09,.04,-1.26,0,1.26,"honey",.01,r2=.02)
    if not PART: pirateflag()
    water()
def pirateflag():
    x,z=-.22,2.32
    sheet(lambda u,v:(x+.03+.56*u,-.05*math.sin(u*6.0)*u,z+.36*v-.05*u),"navy",30,12,.03)
    for k in(.40,.64): loft([(x+.03+.56*k,-.05*math.sin(k*6.0)*k-.025,z+.12-.05*k,.036),(x+.03+.56*k,-.05*math.sin(k*6.0)*k-.025,z+.24-.05*k,.036)],"snow",n=20)
def sub():
    "A gull has taken the best seat."
    U1,U0=.21,.545
    loft([(-1.36,0,.10,.10),(-1.05,0,.10,.30),(-.55,0,.12,.47),(.10,0,.12,.52),(.50,0,.12,.505),(.80,0,.12,.477),(1.0,0,.12,.424),(1.15,0,.12,.357),(1.28,0,.12,.267),(1.36,0,.12,.18),(1.405,0,.12,.09),(1.42,0,.12,.01)],"teal",k=12,n=96,col=lambda u,a: "belly" if U0<u<U0+.02 or U1<u<U1+.02 else "teal")
    box(.74,.46,.50,.04,0,.48,"teal",.18); ring(.215,.035,.04,0,.985,"mustard",axis="z").scale=(1.4,.85,1)
    box(.40,.05,.10,.10,-.225,.74,"glass",.02); box(.05,.24,.10,.40,0,.74,"glass",.02)
    for x in(-.56,-.02,.52): cyl(.135,.10,x,-.485,.24,"honey",.03,axis="y").rotation_euler=(math.radians(74),0,0); cyl(.092,.12,x,-.495,.243,"glass",.02,axis="y").rotation_euler=(math.radians(74),0,0)
    loft([(.16,0,.9,.045),(.16,0,1.34,.045),(.22,0,1.46,.05),(.36,0,1.47,.055)],"mustard",k=8,n=32); cyl(.075,.07,.42,0,1.47,"honey",.01,axis="x"); cyl(.055,.09,.425,0,1.47,"glass",.01,axis="x")
    flat([(-1.30,.18),(-.92,.36),(-1.10,.74),(-1.36,.74)],.09,"mustard",.03); loft([(-1.12,-.10,.1,.14,.04),(-1.22,-.52,.1,.10,.03)],"mustard")
    def gull(): ball(.13,0,0,.12,"snow",(1.35,.9,.9)); ball(.09,.13,0,.27,"snow"); cyl(.026,.09,.25,0,.265,"beak",.004,r2=.006,axis="x"); loft([(.05,-.10,.15,.03,.06),(-.12,-.11,.14,.025,.06),(-.26,-.05,.16,.02,.03)],"saucer"); ball(.017,.18,-.07,.29,"ink"); [rod((.02,s*.04,-.02),(.02,s*.04,.06),.012,"beak") for s in(-1,1)]
    place(gull,-.18,0,1.02,-28,1.15); water()
def turtle():
    "It has been asleep for a hundred years, and the tree liked it there."
    def f():
        loft([(.86,0,.10,.20),(1.10,0,.24,.20),(1.36,0,.36,.235),(1.50,0,.34,.20)],"turt",k=10)
        for s in(-1,1): loft([(.62,s*.66,.02,.20,.07),(.72,s*1.02,.05,.19,.06),(.52,s*1.30,.03,.09,.04)],"turt"); loft([(-.78,s*.52,.0,.16,.07),(-1.05,s*.72,.03,.11,.05)],"turt")
        loft([(-1.0,0,.05,.10),(-1.26,0,.08,.03)],"turt")
    paint(mold(f,"turt",.022,7),lambda p: mix("turt",(.42,.62,.38),step(-min(math.dist(p,q) for q in((1.30,-.12,.56),(1.42,.10,.55),(.72,-1.0,.10),(.56,-1.15,.08),(1.12,-.14,.40))),-.075,.03)*.8))
    eye(1.53,-.17,.44,.045); eye(1.62,.10,.44,.045)
    o=lathe([(0,.62),(.42,.58),(.74,.44),(.94,.22),(1.0,.0),(.9,-.2),(0,-.2)],"shell",smooth=10,n=128); o.scale=(1.08,.92,1)
    def hexes(p):
        a=math.atan2(p.y,p.x); r=math.hypot(p.x,p.y); q=abs((a*7/math.pi)%1-.5) # the seams
        return mix("shell","shelld",max(step(q,.44,.05) if r>.55 else 0,step(-abs(r-.955),-.022,.02)))
    paint(o,hexes)
    h=lathe([(0,.76),(.30,.74),(.58,.62),(.70,.50),(.66,.40),(0,.40)],"beach",smooth=8,n=96); h.scale=(1.05,.95,1)
    h=lathe([(0,.86),(.26,.83),(.44,.73),(.46,.64),(0,.6)],"grass",smooth=8,n=96); h.location=(-.06,.06,0)
    loft([(-.10,.08,.74,.075),(-.04,.06,1.10,.06),(.10,.02,1.46,.05),(.18,.0,1.66,.05)],"wood",k=10)
    for i in range(7):
        a=i*2*math.pi/7+.35; ca,sa=math.cos(a),math.sin(a); loft([(.18,0,1.68,.05,.03),(.18+.28*ca,.28*sa,1.80,.115,.028),(.18+.54*ca,.54*sa,1.66,.10,.025),(.18+.68*ca,.68*sa,1.42,.02,.012)],"palm",k=8,n=24)
    for x,y in((.24,-.07),(.12,-.05)): ball(.06,x,y,1.62,"timberd")
    for i in range(16): a=i*math.pi/8; ball(.036,.715*1.05*math.cos(a),.715*.95*math.sin(a),.505,"lampy")
    def tent(): gable(.42,.36,.34,c="coral",b=.02); flat([(-.10,0),(.10,0),(0,.22)],.05,"lampy" if dark() else "ink",.005).location=(0,-.175,.01)
    place(tent,.34,-.24,.63,18); water()
def liner():
    "Dressed with lights from bow to stern."
    st=[(-2.05,.20,.62),(-1.85,.38,.58),(-1.2,.46,.52),(.2,.46,.52),(1.1,.38,.58),(1.75,.17,.70),(2.12,.02,.80)]
    hull(st,lambda t: "funnel" if t>1 else "snow" if t<.28 else "hull",lip=.04)
    for i in range(15): x=-1.62+.21*i; w=.455 if x<.4 else .455-.10*((x-.4)/.9)**1.6; cyl(.043,.05,x,-w,.24,"glass" if (i*5)%7 or not dark() else "pane",.006,axis="y")
    def deck(w,d,x,z,n): box(w,d,.20,x,0,z,"snow",.05); [box(w*.74/n,.04,.085,x-w*.43+(i+.5)*w*.86/n,-d/2,z+.06,"glass",.012) for i in range(n)]; box(.04,d*.6,.085,x+w/2,0,z+.06,"glass",.012)
    deck(2.70,.70,-.25,.50,13); deck(2.15,.58,-.22,.695,10); deck(.50,.62,.72,.885,3)
    for x in(-.88,-.32,.24):
        place(lambda: (lathe([(0,0),(.165,0),(.165,.40),(0,.40)],"funnel"),lathe([(0,0),(.172,0),(.172,.14),(0,.14)],"hull",z=.40),lathe([(0,0),(.17,0),(.17,.05),(0,.05)],"snow",z=.28)),x,0,.88,pitch=-9)
    for x in(-1.02,-.62,-.22,.18): ball(.07,x,-.33,.77,"honey",(1.5,.7,.6))
    cyl(.022,.72,1.02,0,.70,"snow",.004); cyl(.022,.62,-1.60,0,.55,"snow",.004)
    swag((2.08,0,.86),(1.02,0,1.44),.05,5,.042); swag((1.02,0,1.44),(-1.60,0,1.20),-.26,12,.042); swag((-1.60,0,1.20),(-2.02,0,.68),.04,3,.042)
    for x,z,r in((-.98,1.62,.09),(-1.16,1.76,.12),(-1.40,1.88,.15)): ball(r,x,0,z,"smoke")
    water()
def flamingo():
    "Sunglasses on, and a duck along for the ride."
    o=ring(.72,.31,0,0,.13,"pinky",axis="z"); o.scale=(1.12,1,1)
    loft([(.72,0,.28,.20),(.98,0,.58,.155),(.98,0,.98,.135),(.80,0,1.30,.135),(.92,0,1.60,.15),(1.12,0,1.58,.15)],"pinky",k=12,n=48)
    ball(.205,1.02,0,1.60,"pinky",(1.12,.95,.95)); loft([(1.18,0,1.56,.115),(1.36,0,1.48,.09)],"snow"); loft([(1.40,0,1.45,.085),(1.46,0,1.32,.03)],"ink")
    for s in(-1,1): ball(.118,1.09,s*.180,1.63,"ink",(1,.32,.92)); rod((1.06,s*.20,1.65),(.84,s*.15,1.67),.018,"ink")
    tube([(1.16,-.16,1.67),(1.225,0,1.70),(1.16,.16,1.67)],.02,"ink")
    for s in(-1,1): [loft([(.30-.04*k,s*(1.00+.035*k),.24+.03*k,.05,.13-.02*k),(-.02-.05*k,s*(1.055+.035*k),.27+.07*k,.055,.20-.03*k),(-.40-.10*k,s*(.96+.04*k),.38+.14*k,.045,.12-.015*k),(-.58-.12*k,s*(.88+.04*k),.48+.18*k,.03,.03)],("pinky","pinkyd")[k%2],k=10) for k in(0,1)]
    for y,z in((-.13,.60),(.13,.60),(0,.70)): loft([(-.88,y*.6,.36,.10,.05),(-1.10,y,z-.02,.10,.045),(-1.24,y*1.3,z+.06,.03,.02)],"pinkyd")
    for i in range(16): a=i*2*math.pi/16+.1; ball(.045,.80*math.cos(a)*1.12+.0,.72*math.sin(a)*1.08,.425,"l%d"%(i%4)) if abs(a%6.283)>.25 else 0
    cyl(.56,.05,0,0,.08,"foam",.02)
    def duck(): ball(.26,0,0,.18,"duck",(1.25,1,.85)); loft([(-.22,0,.22,.12),(-.38,0,.38,.03)],"duck"); ball(.185,.16,0,.50,"duck"); loft([(.32,0,.47,.07,.035),(.42,0,.46,.055,.02)],"beak"); eye(.27,-.13,.55,.028); eye(.30,.10,.55,.028); loft([(.08,-.24,.22,.03,.08),(-.14,-.26,.24,.03,.07),(-.26,-.22,.30,.02,.03)],"duckd")
    place(duck,-.10,-.02,.10,-32,1.05); water()
def serpent():
    "Knitted scarf, harbour lights along its back."
    P=[(-2.10,0,.78,.045),(-1.98,0,.50,.075),(-1.80,0,.0,.13),(-1.56,0,-.32,.19),(-1.34,0,.02,.23),(-1.08,0,.24,.25),(-.82,0,.02,.27),(-.58,0,-.40,.28),(-.34,0,.06,.31),(.0,0,.40,.33),(.34,0,.06,.33),(.56,0,-.42,.32),(.80,0,-.1,.31),(.96,0,.42,.27),(.94,0,.90,.215),(.92,0,1.26,.20),(1.04,0,1.52,.20)]
    Q=curve(P,12)
    def c(u,a): v=math.sin(a); return mix("teal",(.80,.93,.78),step(-v,.62,.12))
    loft(P,"teal",k=12,n=64,col=c)
    def head(): ball(.27,.10,0,.0,"teal",(1.12,.95,.92)); loft([(.20,0,-.03,.21),(.44,0,-.08,.175)],"teal")
    o=mold(head,"teal",.018,8); o.location=(1.04,0,1.62); eye(1.24,-.225,1.70,.05); eye(1.36,.17,1.70,.05)
    for s in(-1,1): ball(.022,1.64,s*.07,1.60,"teald"); loft([(1.02,s*.14,1.84,.05),(.94,s*.20,2.06,.03)],"mustard"); ball(.055,.95,s*.215,2.13,"lampy")
    for p,q in zip(Q[::9],Q[1::9]):
        x,_,z,r=p
        if z+r>.10 and not(x>.70 and z<.40) and z<1.5: t=Vector((q[0]-x,0,q[2]-z)).normalized(); nrm=Vector((-t.z,0,t.x)); w=Vector((x,0,z))+nrm*r*.98; k=.5+.9*r; b=t*.13*k; made([w-b+Vector((0,-.035,-.02)),w-b+Vector((0,.035,-.02)),w+b+Vector((0,.035,-.02)),w+b+Vector((0,-.035,-.02)),w+nrm*.21*k-b*.6+Vector((0,-.02,0)),w+nrm*.21*k-b*.6+Vector((0,.02,0))],[(0,1,2,3),(0,3,4),(1,5,2),(0,4,5,1),(3,2,5,4)],"mustard",.02)
    r=ring(.225,.085,.93,0,1.10,"coral",axis="z"); sheet(lambda u,v:(1.10+.03*v+(u-.5)*.27*.866,-.285-.03*v+(u-.5)*.27*.5,1.12-.52*v),"coral",8,40,.07,col=lambda u,v:"belly" if .66<v<.76 or .85<v<.95 else "coral",b=.02); flat([(-.02,0),(.10,.16),(.02,.36),(-.05,.24),(-.18,.34),(-.17,.12)],.07,"mustard",.03,smooth=8).location=(-2.09,0,.72)
    swag((.02,-.12,.80),(.80,-.10,1.36),.14,5,.05); swag((-1.08,-.10,.54),(-.02,-.12,.80),.16,6,.05); swag((-2.02,-.06,.66),(-1.10,-.10,.54),.12,4,.05)
    water()

# ---- up in the air. The middle of the picture is height .82.
def pipballoon():
    "Pip, but enormous, and with a basket."
    def ballpart():
        o=dot(); b=o.data.materials[0].node_tree.nodes["Principled BSDF"]
        if dark(): b.inputs["Emission Strength"].default_value=.62
        def look():
            for s in(-1,1): x=s*.27; tube([on(x,-.12),on(x,-.01),on(x,.10)],.098,"lit")
        e=bpy.data.objects.new("p",None); bpy.context.collection.objects.link(e); before=set(bpy.data.objects); look()
        for q in set(bpy.data.objects)-before: q.parent=e; q.location.z-=PZ
        for q in list(e.children):
            if q.type=="CURVE": q.location=(0,0,-PZ)
        e.location=(0,0,PZ); e.rotation_euler=(math.radians(-16),0,math.radians(30))
    ballpart()
    lathe([(0,.10),(.40,.16),(.36,-.02),(.30,-.08),(0,-.08)],"coral",b=.02); ring(.315,.045,z=-.07,c="honey",axis="z")
    for a in range(4): w=math.radians(75+90*a); rod((.29*math.cos(w),.29*math.sin(w),-.06),(.25*math.cos(w),.25*math.sin(w),-.50),.017,"timberd")
    lathe([(0,-.86),(.21,-.86),(.27,-.80),(.31,-.50),(0,-.50)],"timber",b=.03); ring(.31,.05,z=-.50,c="honey",axis="z")
    for i in range(12): a=i*math.pi/6; ball(.042,.345*math.cos(a),.345*math.sin(a),-.63+.03*math.cos(i*math.pi),"lampy")
    ball(.09,0,0,-.40,"lampy")
def skywhale():
    "Runs on clouds, with a cabin for the crew."
    def f():
        loft([(-1.62,0,1.52,.09),(-1.34,0,1.26,.16),(-.95,0,1.12,.30),(-.35,0,1.10,.52),(.30,0,1.08,.63),(.80,0,1.08,.55),(1.05,0,1.10,.42)],"peri",k=10)
        for t in(-1,1): loft([(-1.60,t*.02,1.52,.10,.05),(-1.72,t*.28,1.72,.15,.055),(-1.82,t*.54,1.80,.05,.03)],"peri"); loft([(.52,t*.50,.96,.19,.07),(.40,t*.88,1.10,.18,.06),(.12,t*1.16,1.36,.08,.04)],"peri")
    o=mold(f,"peri",.022,8)
    stars=[(-.30,-.20,.035),(.05,-.35,.045),(.35,-.12,.04),(-.65,-.05,.035),(.10,.05,.03),(-.05,-.10,.028),(.60,-.30,.035),(-.45,-.33,.028),(.45,.15,.035),(-.95,-.08,.028),(-.2,.2,.035)]
    def c(p):
        low=step(-p.z+.10*p.x,-.93,.05) if abs(p.y)<.62 and p.x>-1.1 else 0; q=mix("peri","belly",low)
        if low>.5 and p.x>-.2: q=mix(q,(.80,.80,.90),step(math.sin(p.y*34),.55,.3)*.8)
        return q
    paint(o,c); h=over(o,0,0)
    for x,y,r in stars: ball(r,*h(x,y,.0),"lampy")
    eye(1.05,-.45,1.20,.055)
    def cabin():
        box(1.10,.46,.20,0,0,0,"timber",.09); box(.96,.40,.24,0,0,.17,"belly",.04); box(1.14,.52,.07,0,0,.40,"coral",.03)
        for x in(-.33,0,.33): box(.20,.04,.15,x,-.195,.21,"glass",.02)
        box(.04,.24,.15,.475,0,.21,"glass",.02); ball(.05,.60,0,.10,"lampy")
        for x in(-.40,.40): [rod((x,y,.42),(x*.9,y*1.5,.86),.018,"timberd") for y in(-.18,.18)]
    place(cabin,-.10,0,-.16)
    for x,z,r in((.28,1.80,.10),(.22,1.98,.15),(.38,2.06,.12),(.20,2.16,.12)): ball(r,x,0,z,"smoke")
def biplane():
    "The pilot is a very good dog."
    bpy.context.scene.cycles.samples=300
    def plane():
        loft([(.70,0,0,.25),(.40,0,.0,.275),(-.05,0,.0,.25),(-.60,0,.05,.15),(-1.12,0,.12,.07)],"duck",k=10,n=64); cyl(.262,.16,.74,0,0,"coral",.05,axis="x"); ball(.11,.86,0,0,"snow",(1.2,1,1))
        for t in(0,1): place(lambda: loft([(0,0,-.50,.05,.022),(0,0,-.18,.075,.03),(0,0,.18,.075,.03),(0,0,.50,.05,.022)],"timber"),.92,0,0,roll=58+90*t) if t==0 else 0
        dress(cyl(.55,.012,.93,0,0,"snow",0,axis="x"),sheer("prop",(1,1,1),.20))
        def wing(x,z,w):
            sheet(lambda u,v:(x+(.215-.08*(abs(2*u-1)**6))*math.cos(math.pi*(1-v)),(u-.5)*w,z+.035*math.sin(math.pi*v)),"cream",60,14,.055,col=lambda u,v:"coral" if .085<min(u,1-u)<.18 else "belly",b=.02)
        wing(.22,-.20,2.15); wing(.42,.52,2.45)
        for y in(-.82,.82): [rod((x,y,-.18),(x+.20,y*1.02,.52),.026,"timber") for x in(.08,.34)]
        for y in(-.18,.18): rod((.30,y*.9,.16),(.42,y*1.4,.52),.024,"timber")
        flat([(-1.22,.12),(-.86,.14),(-1.02,.50),(-1.16,.55),(-1.28,.46)],.07,"coral",.03); loft([(-1.06,-.42,.16,.12,.03),(-1.02,0,.16,.16,.035),(-1.06,.42,.16,.12,.03)],"belly")
        for y in(-.30,.30): cyl(.15,.10,.34,y,-.48,"ink",.04,axis="y"); cyl(.07,.12,.34,y,-.48,"honey",.02,axis="y"); rod((.28,y*.5,-.18),(.34,y,-.48),.025,"timber")
        ring(.20,.035,-.30,0,.205,"timber",axis="z")
        def dog():
            ball(.215,0,0,.46,"belly"); loft([(.14,0,.41,.115),(.28,0,.385,.095)],"belly"); ball(.046,.375,0,.42,"ink"); ring(.212,.026,0,0,.53,"timberd",axis="z")
            for s in(-1,1): loft([(-.04,s*.17,.62,.06,.05),(-.10,s*.27,.50,.09,.045),(-.11,s*.26,.32,.06,.035)],"timber"); cyl(.070,.06,.185,s*.092,.54,"ink",.015,axis="x")
        place(dog,-.30,0,.03,-10)
        loft([(-.44,0,.30,.055,.05),(-.70,-.02,.42,.07,.03),(-.92,.04,.36,.075,.022),(-1.24,-.03,.48,.08,.022)],"coral",k=10); ring(.165,.055,-.30,0,.285,"coral",axis="z")
        ball(.05,.22,-1.08,-.18,"lred"); ball(.05,.34,-1.24,.53,"lred"); ball(.05,.34,1.24,.53,"l3"); ball(.06,.60,-.20,-.17,"lampy"); ball(.045,-1.26,0,.50,"lampy")
    place(plane,.12,0,.84,rot=-4,pitch=-9,roll=10)
def ufo():
    "Only borrowing the cow."
    z=1.38; n=dark(); bpy.context.scene.cycles.samples=900 # a beam is mostly air, and air is grainy
    lathe([(0,z-.20),(.42,z-.20),(.60,z-.14),(1.16,z-.0),(1.22,z+.05),(1.16,z+.10),(.62,z+.24),(.52,z+.27),(0,z+.27)],"saucer",b=.03,n=128); lathe([(0,z-.26),(.36,z-.26),(.46,z-.14),(0,z-.1)],"saucerd",b=.03)
    for i in range(14): a=i*2*math.pi/14+.1; ball(.062,.98*math.cos(a),.98*math.sin(a),z+.145,("sun","l0","l2")[i%3])
    ring(.53,.05,z=z+.27,c="honey",axis="z")
    ball(.20,0,0,z+.44,"mint",(1,1,1.15)); [rod((s*.05,0,z+.6),(s*.10,0,z+.80),.014,"mint") for s in(-1,1)]; [ball(.034,s*.10,0,z+.81,"mint") for s in(-1,1)]; ball(.066,.085,-.147,z+.50,"snow"); ball(.036,.115,-.20,z+.51,"ink")
    dress(ball(.50,0,0,z+.28,"snow",(1,1,1.22)),sheer("dome",(.86,.97,1),.10,edge=.55,shine=True))
    top=z-.25; bot=-.42
    def fade(t):
        g=t.nodes.new("ShaderNodeNewGeometry"); q=t.nodes.new("ShaderNodeSeparateXYZ"); r=t.nodes.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value=bot; r.inputs["From Max"].default_value=top; r.inputs["To Min"].default_value=.0; r.inputs["To Max"].default_value=.42 if n else .34
        t.links.new(g.outputs["Position"],q.inputs[0]); t.links.new(q.outputs["Z"],r.inputs["Value"]); return r.outputs[0]
    bpy.ops.mesh.primitive_cone_add(vertices=96,radius1=.74,radius2=.33,depth=top-bot,location=(0,0,(top+bot)/2),end_fill_type="NOTHING"); o=finish(bpy.context.object,"snow",0); dress(o,sheer("beam",(1,.93,.62),fade,glow=1.1 if n else .55)); o.visible_shadow=False
    for h,r,k in((top-.02,.33,.032),(.52,.515,.022),(.02,.625,.022)): q=ring(r,k,z=h,c="sun",axis="z"); q.visible_shadow=False
    if not PART: cow()
def cow():
    def f():
        def b(): ball(.23,0,0,.30,"snow",(1.35,.9,.9)); ball(.15,.33,0,.42,"snow",(1.1,.9,1)); [loft([(x,y,.22,.06),(x+q,y,.03,.05)],"snow") for x,q in((-.17,-.05),(.17,.05)) for y in(-.11,.11)]
        o=mold(b,"snow",.014,6); paint(o,lambda p: mix("belly","ink",max(step(-math.dist(p,q),-r,.03) for q,r in(((-.12,-.20,.40),.13),((.12,-.15,.24),.09),((.0,.1,.52),.12),((.33,-.12,.52),.075)))))
        loft([(.44,0,.375,.09),(.50,0,.365,.08)],"rose",n=24); [ball(.05,.30,s*.16,.47,"ink",(.6,1.3,.6)) for s in(-1,1)]; ball(.022,.42,-.12,.47,"ink"); [loft([(.30,s*.07,.54,.025),(.31,s*.10,.62,.012)],"ivory") for s in(-1,1)]; ball(.06,-.02,0,.09,"rose"); tube([(-.30,0,.36),(-.42,-.02,.40),(-.46,-.04,.52)],.018,"belly"); ball(.035,-.46,-.04,.54,"ink")
    place(f,-.02,0,.03,rot=-12,pitch=-14,roll=8,s=.98)
def beamcow():
    "The cow by itself, lit as if the beam were there."
    if dark(): l=bpy.data.lights.new("beam","POINT"); l.energy=60; l.color=(1,.80,.42); l.shadow_soft_size=.3; o=bpy.data.objects.new("beam",l); bpy.context.collection.objects.link(o); o.location=(.35,-.7,1.15)
    cow()
def koi():
    "Sewn from cloth, and swims anyway. The little one is learning."
    g=.45 if dark() else 0
    def fish():
        P=[(1.18,0,.0,.33),(.92,.02,.03,.40),(.45,.0,.05,.42),(.0,-.05,.0,.36),(-.42,-.02,-.06,.27),(-.80,.08,-.04,.185),(-1.08,.12,.04,.13)]
        random.seed(11); spot=[(.30,1.5,.13),(.44,2.6,.09),(.52,1.0,.10),(.68,1.9,.10),(.80,.9,.07),(.36,-.6,.08),(.62,3.4,.07),(.60,-.3,.06)]
        def c(u,a):
            if u<.055: return "belly"
            q=C["belly"]
            if u<.23: q=mix("lred","belly",step(-math.sin(a),.35,.25)); return q
            for w,b,r in spot: q=mix(q,"lred" if (w*10)%2<1.4 else "hull",step(-math.hypot(u-w,((a-b+math.pi)%(2*math.pi)-math.pi)*.115),-r,.016))
            row=u*24; k=int(row); d=math.hypot(row-k-1.0,(((a*14/(2*math.pi)+.5*(k%2))%1)-.5)*1.5); return mix(q,(.90,.62,.55),step(-abs(d-.80),-.10,.10)*.42*(1 if u<.9 else 0))
        loft(P,"snow",k=22,n=160,caps=False,col=c,glow=.8 if dark() else 0)
        o=ring(.335,.05,0,0,0,"honey",axis="z"); o.rotation_euler=(0,math.pi/2,0); o.location=(1.19,0,0); lathe([(0,0),(.32,0),(.32,.01),(0,.01)],"funnel",b=0).rotation_euler=(0,math.pi/2,0)
        [setattr(q,"location",(1.02,0,0)) for q in[bpy.context.collection.objects[-1]]]
        for s in(-1,1): cyl(.115,.05,.86,s*.375,.13,"snow",.02,axis="y").rotation_euler=(math.radians(90-s*18),0,0); cyl(.062,.07,.865,s*.392,.135,"ink",.02,axis="y").rotation_euler=(math.radians(90-s*18),0,0)
        for s in(-1,1): sheet(lambda u,v:(-1.05-.62*u,.12+s*(.02+.10*u)+.06*math.sin(u*4),.04+s*(.06+.42*u**.8)*(.35+.65*v)-.05*math.sin(u*5)),"lred",24,10,.03,col=lambda u,v: "belly" if u>.80 else "lred",glow=g)
        sheet(lambda u,v:(.42-.75*u-.18*v,-.02,.42-.10*u*u+v*.30*math.sin(math.pi*min(1,.18+u*.9))),"lred",24,10,.03,col=lambda u,v:"belly" if v>.75 else "lred",glow=g)
        for s in(-1,1): sheet(lambda u,v:(.50-.32*v-.36*u,s*(.36+.42*u),-.12-.22*u+.10*v*u),"lred",16,10,.03,col=lambda u,v:"belly" if u>.75 else "lred",glow=g)
    place(fish,.12,.05,1.12,rot=-6,pitch=-6); place(fish,-.42,-.55,.12,rot=2,pitch=-12,s=.42)
def dragon():
    "Still working on the fire."
    if PART in(None,"wings"): dragonwings()
    if PART=="wings": return
    def f():
        loft([(-1.18,-.10,.62,.03),(-1.06,-.10,.34,.08),(-.78,-.06,.16,.13),(-.42,0,.24,.23),(-.08,0,.52,.35),(.08,0,.86,.29),(.18,0,1.14,.20)],"drag",k=10)
        ball(.33,.30,0,1.42,"drag",(1.08,1,.95)); loft([(.45,0,1.34,.21),(.66,0,1.30,.17)],"drag")
        for s in(-1,1): loft([(-.10,s*.24,.40,.17),(.08,s*.30,.20,.12),(.24,s*.30,.10,.10)],"drag"); loft([(.16,s*.22,.92,.09),(.36,s*.26,.80,.075),(.46,s*.22,.84,.075)],"drag"); loft([(.12,s*.26,1.54,.08,.05),(-.06,s*.42,1.66,.03,.02)],"drag")
    o=mold(f,"drag",.018,8)
    def c(p):
        q=C["drag"]
        if abs(p.y)<.26 and p.z<1.18 and p.x>-.6:
            front=(.32 if p.z>.55 else .20+.25*(p.z-.2)); line=-.02+.10*(p.z-.5)*(1 if p.z>.5 else -4); w=step(p.x-(.10 if p.z>.7 else .02),.06,.05)*step(.20-abs(p.y),.0,.05); q=mix(q,mix("ivory",(.95,.74,.42),step(math.sin(p.z*42),.6,.4)*.6),w)
        return q
    paint(o,c)
    for x,z,r,t in((.12,1.70,.085,-22),(.0,1.46,.085,-75),(.05,1.16,.085,-78),(-.12,.94,.09,-66),(-.27,.68,.09,-50),(-.47,.38,.08,-32),(-.77,.22,.065,-8)): place(lambda: cyl(r,r*2,0,0,0,"mustard",.01,r2=.012),x,0,z,pitch=t)
    for s in(-1,1): loft([(.22,s*.14,1.68,.055),(.16,s*.20,1.86,.042),(.20,s*.23,1.98,.016)],"ivory"); ball(.024,.81,s*.06,1.38,"dragd")
    eye(.56,-.245,1.50,.055); eye(.655,.115,1.525,.05)
    if PART is None: dragonfire()
def dragonwings():
    for s in(-1,1):
        def wing():
            P=[(0,0),(.16,.52),(.62,.86),(1.10,.80),(.85,.56),(.80,.36),(.58,.28),(.52,.17),(.29,.09),(.10,-.08)]
            place(lambda: flat(curve([P[0],P[1],P[2],P[3]],6)+P[4:],.05,"plum",.02),rot=0); [tube([(0,0,0),(a*.5-.02,0,b*.5+.05),(a,0,b)],.036,"dragd") for a,b in((1.08,.79),(.80,.37),(.50,.18))]
        place(wing,-.10,s*.12,.98,rot=-138 if s<0 else 66,s=.92 if s<0 else 1.05,pitch=-8)
def dragonfire():
    for x,z,r,c in((.99,1.28,.10,"sun"),(1.16,1.27,.135,"sun"),(1.34,1.31,.10,"lred"),(1.24,1.42,.075,"lred"),(1.47,1.36,.06,"lred")): ball(r,x,0,z,c,(1.15,1,1))
# ---- and more on the grass
def circus():
    "The seal has been practising all week."
    n=16; K=.86
    def stripe(p): a=(math.atan2(p.y,p.x)+math.pi)/(2*math.pi); return "coral" if int(a*n+.5)%2 else "belly"
    def cone(pr): o=lathe(pr,"snow",b=0,n=n*8); return facepaint(o,stripe)
    cone([(K,0),(K*.985,.2),(K*.97,.45),(K*.96,.66)]); cone(curve([(1.10,.60),(.86,.80),(.52,1.08),(.24,1.50),(.05,1.98)],10))
    for i in range(n): a=i*2*math.pi/n-math.pi; place(lambda: cyl(.205,.055,0,0,0,"coral" if i%2 else "belly",.02,axis="x"),1.055*math.cos(a),1.055*math.sin(a),.62,rot=math.degrees(a))
    ring(1.10,.038,z=.645,c="honey",axis="z"); cyl(.028,.55,0,0,1.92,"timber",.005)
    sheet(lambda u,v:(.03+.42*u,.04*math.sin(u*7)*u,2.25+.22*v*(1-u)+.11*u-.0),"bluebell",20,8,.03); ball(.05,0,0,2.48,"honey")
    def door():
        box(.44,.10,.46,0,-.86,0,"lampy" if dark() else "ink",.02); cyl(.22,.10,0,-.86,.46,"lampy" if dark() else "ink",.02,axis="y")
        for s in(-1,1): loft([(s*.20,-.93,.64,.05,.05),(s*.21,-.94,.44,.09,.05),(s*.28,-.94,.25,.05,.045),(s*.26,-.95,.05,.085,.05)],"honey")
    place(door,rot=8)
    for i in range(0,n,2): a=(i+.5)*2*math.pi/n; P=[(1.10,.64),(.86,.83),(.52,1.11),(.25,1.52)]; cord([(r*math.cos(a),r*math.sin(a),z) for r,z in P],4,.036,r=0,cols=("lampy",))
    def seal():
        def f(): loft([(-.34,0,.09,.05),(-.18,0,.12,.13),(.02,0,.20,.17),(.10,0,.42,.13),(.14,0,.58,.12)],"hull"); loft([(.18,0,.62,.10),(.28,0,.68,.055)],"hull"); [loft([(.04,s*.13,.16,.06,.03),(.12,s*.28,.04,.075,.025)],"hull") for s in(-1,1)]; [loft([(-.34,s*.02,.08,.05,.025),(-.48,s*.10,.07,.05,.02)],"hull") for s in(-1,1)]
        mold(f,"eleph",.014,6); ball(.022,.205,-.095,.655,"ink"); ball(.026,.33,0,.71,"ink")
        o=ball(.15,.30,0,.90,"snow"); paint(o,lambda p: ("coral","belly","honey","belly","bluebell","belly")[int((math.atan2(p.y,p.x)+math.pi)/(2*math.pi)*5.999)])
    lathe([(0,0),(.27,0),(.25,.17),(0,.17)],"bluebell",x=.98,y=-.98,b=.02); ring(.26,.025,.98,-.98,.16,"honey",axis="z"); place(seal,.94,-.98,.17,rot=-20,s=.98)
def icecream():
    "Two scoops, and a penguin who keeps things cold."
    def f():
        box(1.62,.90,.80,-.22,0,.22,"belly",.12); box(1.64,.92,.24,-.22,0,.20,"pinky",.10); box(.62,.86,.42,.82,0,.22,"pinky",.13); box(.40,.80,.42,.66,0,.56,"belly",.12)
        box(.05,.62,.26,.855,0,.64,"glass",.02); box(.22,.04,.24,.70,-.405,.64,"glass",.02)
        box(.86,.05,.40,-.38,-.445,.50,"lampy" if dark() else "hull",.02); box(.98,.20,.05,-.38,-.53,.46,"honey",.02)
        for i in range(6):
            o=box(.172,.40,.05,-.81+.172*i,-.62,.93,"coral" if i%2==0 else "belly",.02); o.rotation_euler[0]=.42; cyl(.086,.045,-.81+.172*i,-.805,.865,"coral" if i%2==0 else "belly",.01,axis="y")
        def pen(): ball(.15,0,0,.08,"hull",(1,.9,1.2)); [loft([(s*.13,0,.16,.03,.05),(s*.21,-.03,.02,.02,.04)],"hull") for s in(-1,1)]; ball(.13,0,0,.26,"hull"); ball(.105,0,-.055,.24,"snow",(1,.75,.85)); ball(.115,0,-.062,.07,"snow",(1,.8,1.2)); cyl(.03,.07,0,-.15,.245,"beak",.004,r2=.005,axis="y"); [ball(.018,s*.045,-.128,.285,"ink") for s in(-1,1)]; lathe([(0,0),(.105,0),(.11,.03),(.085,.05),(.09,.12),(0,.13)],"snow",z=.35,b=.015)
        place(pen,.42,-.10,1.13,34,1.12); [place(lambda: loft([(-.02,0,0,.05,.025),(.07,0,0,.055,.02)],"beak"),.42+a,-.10+b,1.035,-56) for a,b in((-.05,-.09),(.07,-.03))]
        for x in(-.62,.62):
            for y in(-.40,.40): cyl(.20,.14,x,y,.20,"ink",.05,axis="y"); cyl(.10,.16,x,y,.20,"belly",.03,axis="y")
        for y in(-.28,.28): cyl(.07,.05,1.14,y,.40,"lampy",.015,axis="x")
        box(.05,.62,.10,1.12,0,.22,"mustard",.02)
        def cone():
            o=lathe([(0,0),(.05,0),(.29,.62),(.31,.70),(0,.70)],"waffle",b=.02,n=128); ball(.32,0,0,.86,"pinky",(1.05,1.05,.92)); ball(.26,.0,0,1.20,"mint",(1.05,1.05,.95)); ball(.075,.02,0,1.49,"lred")
            for i in range(9): a=i*2*math.pi/9; ball(.085,.29*math.cos(a),.29*math.sin(a),.71,"pinky")
            for i in range(9): a=i*2*math.pi/9+.3; ball(.07,.235*math.cos(a),.235*math.sin(a),1.05,"mint")
            for k,(a,z) in enumerate(((-.6,1.28),(-1.5,1.32),(-1.1,1.16),(-.2,1.18),(-2.1,1.24),(-1.0,1.40))): r=.272*math.cos(math.asin(min(1,abs(z-1.20)/.25))); place(lambda: loft([(0,-.03,0,.016),(0,.03,0,.016)],("honey","coral","bluebell")[k%3],n=12),r*math.cos(a),r*math.sin(a),z,rot=k*50)
        place(cone,-.42,.06,.93,pitch=0); lathe([(0,0),(.22,0),(.18,.10),(0,.10)],"pinky",x=-.42,y=.06,z=1.01,b=.02)
        for i in range(8): ball(.034,-.98+.205*i,-.40,1.035,"lampy")
    place(f,0,.05,0,rot=0)
def elephant():
    "Holds the lantern for anyone who is still out."
    def f():
        def b():
            ball(.52,-.18,0,.82,"eleph",(1.22,.98,.95)); ball(.38,.56,0,1.08,"eleph",(1,1,1.05))
            for x,y in((-.55,-.27),(-.55,.27),(.20,-.27),(.20,.27)): loft([(x,y,.60,.21),(x,y,.20,.17),(x,y,.10,.185)],"eleph")
            loft([(.78,0,1.02,.20),(1.02,0,.84,.15),(1.26,0,.92,.12),(1.36,0,1.18,.10),(1.30,0,1.38,.085)],"eleph",k=10)
        mold(b,"eleph",.022,8)
        for s in(-1,1):
            def ear(): ball(.40,-.20,0,0,"eleph",(.92,.17,1.05)); ball(.30,-.20,-s*0-.045,-.02,"eleear",(.92,.15,1.05))
            place(ear,.50,s*.34,1.12,rot=30 if s<0 else -52,roll=-6*s)
            loft([(.80,s*.20,.92,.05),(1.0,s*.24,.84,.042),(1.12,s*.24,.90,.018)],"belly"); 
            for x in(-.55,.20): [ball(.05,x+.10*math.cos(a),s*.27+.17*math.sin(a),.05,"belly",(1,1,.8)) for a in((-1.9,-1.2,-.5) if s<0 else ())]
        eye(.82,-.26,1.20,.045); eye(.90,.18,1.20,.045)
        sheet(lambda u,v:(-.50+.62*u,.545*math.cos(math.pi*(-.06+1.12*v))*(1+.0*u),.83+.53*math.sin(math.pi*(-.06+1.12*v))*(1-.05*(2*u-1)**2)),"coral",24,48,.04,col=lambda u,v:"mustard" if min(v,1-v)<.07 or min(u,1-u)<.12 else "belly" if .20<abs(u-.5)<.27 else "bluebell" if abs(u-.5)<.07 else "coral")
        for i in range(5): ball(.042,-.46+.14*i,-.56,.70,"lampy")
        tube([(-.78,0,.98),(-.90,0,.80),(-.88,0,.58)],.03,"eleph"); ball(.055,-.88,0,.54,"elephd")
        ring(.09,.018,1.29,0,1.52,"timberd"); ball(.215,1.29,0,1.80,"lantern",(1,1,.92)); [cyl(.10,.05,1.29,0,h,"honey",.012) for h in(1.585,1.965)]
    place(f,-.14,0,0,rot=-16)
def coastway():
    "The way of the track, from the side: a hill, then a loop."
    P=[(-1.32,.34,.34),(-1.18,.30,1.10),(-.86,.26,1.74),(-.54,.20,1.40),(-.34,.12,.72),(-.04,.06,.30),(.36,.02,.22)]
    L=[(.62+.56*math.sin(a),.02-.30*a/(2*math.pi),.78-.56*math.cos(a)) for a in[i*2*math.pi/8 for i in range(1,8)]]
    return P+L+[(.88,-.30,.22),(1.20,-.36,.26),(1.34,-.55,.30),(1.16,-.74,.32),(.60,-.78,.32),(-.30,-.74,.34),(-1.0,-.62,.36),(-1.40,-.22,.34),(-1.50,.12,.24)]
def coastline():
    "Points along the track, and at each one: ahead, sideways, up. In the loop up is towards its middle."
    P=curve(coastway(),14,True); N=len(P); up=[]
    for i,p in enumerate(P):
        t=(Vector(P[(i+1)%N])-Vector(P[i-1])).normalized(); w=min(1,2.4*max(0,1-abs(i-10.5*14)/(4.6*14))); u=Vector((0,0,1))*(1-w)+(Vector((.62,p[1],.78))-Vector(p)).normalized()*w; s=t.cross(u).normalized(); up.append((t,s,s.cross(t)))
    return P,up
def coaster():
    "Round cars look the same from every side, so the town can send them round."
    def f():
        P,up=coastline(); N=len(P)
        for k in(-1,1): Q=[tuple(Vector(p)+s*k*.085) for p,(t,s,u) in zip(P,up)]; tube(Q[::2]+[Q[0]],.042,"track")
        for i in range(0,N,5): t,s,u=up[i]; p=Vector(P[i])-u*.02; rod(p-s*.085,p+s*.085,.024,"track")
        for i in list(range(4,6*14,9))+list(range(15*14,N,16)):
            x,y,z=P[i]
            if z>.12: rod((x,y,0),(x,y,z-.03),.030,"belly")
        rod((.62,.42,0),(.62,.10,1.30),.035,"belly") ; rod((-.86,.80,0),(-.86,.28,1.68),.035,"belly"); 
        for i in list(range(8,int(5.6*14),7))+list(range(7*14+3,14*14,7)): t,s,u=up[i]; p=Vector(P[i])-u*.07; ball(.040,*p,"lampy")
        def booth(): box(.40,.32,.36,0,0,0,"belly",.03); box(.24,.04,.17,0,-.165,.13,"lampy" if dark() else "glass",.015); cyl(.36,.24,0,0,.35,"coral",.02,r2=.02); ball(.045,0,0,.60,"lampy")
        place(booth,1.45,.42,0)
        if PART is None:
            W=[0]
            for a,b in zip(P,P[1:]): W.append(W[-1]+math.dist(a,b))
            for w in(1.62,1.98,2.34): i=min(range(N),key=lambda i:abs(W[i]-w)); place(car,*(Vector(P[i])+up[i][2]*CARUP-Vector((0,0,.12))))
    place(f,0,.05,0,rot=30)
CARUP=.13 # from the track to the middle of a car
def car():
    "Round, with a duck in it."
    lathe([(0,0),(.09,0),(.155,.07),(.165,.16),(.12,.17),(0,.13)],"coral",b=.015); ring(.150,.030,0,0,.165,"honey",axis="z")
    def duck(): ball(.098,0,0,.235,"duck"); loft([(.085,0,.22,.036,.018),(.135,0,.215,.028,.012)],"beak",n=20); [ball(.016,.075,sy*.05,.262,"ink") for sy in(-1,1)]
    place(duck,rot=-48)
def onecar():
    "Also says the way it goes: where its foot is, right and up from the foot of the coaster, at 60 even moments of one lap. Fast at the bottom, slow over the top."
    car(); P,up=coastline(); c,q=math.cos(math.radians(30)),math.sin(math.radians(30)); W=[]
    for p,(t,s,u) in zip(P,up): v=Vector(p)+u*CARUP; x,y,z=v.x*c-v.y*q,v.x*q+v.y*c+.05,v.z-.12; W.append((.866*x+.5*y,-.227*x+.393*y+.891*z,v.z))
    T=[0]
    for i in range(len(P)): T.append(T[-1]+math.dist(P[i],P[(i+1)%len(P)])/math.sqrt(2.05-min(1.98,W[i][2])+.12))
    out=[]
    for k in range(60): w=T[-1]*k/60; i=next(i for i in range(len(P)) if T[i+1]>w); f=(w-T[i])/(T[i+1]-T[i]); a,b=W[i],W[(i+1)%len(W)]; out.append("(%.2f, %.2f)"%(a[0]+(b[0]-a[0])*f,a[1]+(b[1]-a[1])*f))
    print("WAY",", ".join(out))
def giantbot():
    "It grew a flower and does not know who to give it to."
    def f():
        for s in(-1,1): box(.36,.46,.20,s*.27,-.04,0,"botd",.08); loft([(s*.26,0,.20,.12),(s*.25,0,.62,.12)],"belly"); ring(.125,.035,s*.255,0,.42,"botd",axis="z")
        box(1.02,.70,.92,0,0,.62,"bot",.20); box(.60,.06,.46,0,-.345,.82,"belly",.05); cyl(.14,.05,-.10,-.385,1.06,"botd",.015,axis="y")
        for sx in(-1,1): ball(.066,-.10+sx*.046,-.415,1.085,"lred",(1,.5,1))
        o=box(.094,.06,.094,-.10,-.415,.995,"lred",.02); o.rotation_euler[1]=math.pi/4
        for i,c in enumerate(("honey","mint","bluebell")): ball(.042,.17,-.385,.94+.115*i,c)
        cyl(.17,.14,0,0,1.52,"botd",.03); box(.92,.70,.62,0,0,1.64,"bot",.18); box(.74,.06,.36,0,-.345,1.76,"hull",.10)
        for s in(-1,1): loft([(s*.17,-.385,1.88,.062),(s*.17,-.385,2.0,.062)],"lampy",n=24); cyl(.13,.12,s*.49,0,1.94,"honey",.03,axis="x")
        cyl(.03,.26,.18,0,2.24,"botd",.005); ball(.075,.18,0,2.54,"lred")
        for s in(-1,1): ball(.19,s*.60,0,1.30,"botd")
        loft([(-.62,0,1.28,.11),(-.80,-.02,.98,.11),(-.80,-.06,.72,.11)],"belly"); ball(.17,-.80,-.07,.60,"bot")
        loft([(.62,0,1.28,.11),(.86,-.12,1.12,.11),(.84,-.46,1.20,.11)],"belly"); ball(.17,.83,-.54,1.24,"bot")
        rod((.83,-.62,1.18),(.85,-.62,1.74),.026,"leafy"); [ball(.085,.85+.12*math.cos(a),-.66,1.80+.12*math.sin(a),"belly",(1,.45,1)) for a in[i*math.pi/3 for i in range(6)]]; ball(.082,.85,-.71,1.80,"sun",(1,.6,1)); loft([(.84,-.62,1.46,.02,.012),(.95,-.63,1.54,.055,.018),(1.02,-.63,1.60,.015,.008)],"leafy",n=20)
        def nest(): ring(.13,.05,0,0,.03,"timber",axis="z"); place(bird,0,0,.02,-60,.95)
        place(nest,-.22,.02,2.24)
    place(f,0,0,0,rot=22)
Q8=.52
def chessboard():
    box(4*Q8+.34,4*Q8+.34,.16,0,0,0,"timber",.05)
    for i in range(4):
        for j in range(4): box(Q8,Q8,.06,(i-1.5)*Q8,(j-1.5)*Q8,.13,"belly" if (i+j)%2 else "hull",.012)
    e=2*Q8+.09
    for i in range(20): t=i/20*4; k=int(t); q=(t-k)*2*e-e; x,y=((q,-e),(e,q),(-q,e),(-e,-q))[k]; ball(.036,x,y,.17,"lampy")
def man(kind,c,x,y,s=1):
    def f():
        lathe([(0,0),(.20,0),(.205,.05),(.17,.09),(.15,.12)],c,b=.012); H=dict(pawn=.30,knight=.16,rook=.34,queen=.62,king=.70,bishop=.48)[kind]
        lathe([(.15,.10),(.10,.18),(.075,.10+H*.6),(.085,.10+H),(0,.10+H)],c,smooth=6); z=.10+H
        if kind!="knight": lathe([(0,0),(.12,0),(.13,.03),(.12,.06),(0,.06)],c,z=z-.02,b=.012)
        if kind=="pawn": ball(.125,0,0,z+.12,c)
        if kind=="rook": lathe([(0,0),(.12,0),(.16,.04),(.16,.20),(0,.20)],c,z=z,b=.012); [box(.07,.07,.08,.115*math.cos(a),.115*math.sin(a),z+.19,c,.012,a) for a in[i*math.pi/2.5 for i in range(5)]]
        if kind=="queen": lathe([(0,0),(.09,0),(.16,.20),(0,.18)],c,z=z+.02,b=.012); [ball(.042,.145*math.cos(a),.145*math.sin(a),z+.24,c) for a in[i*math.pi/3.5 for i in range(7)]]; ball(.065,0,0,z+.27,"sun")
        if kind=="king": lathe([(0,0),(.09,0),(.155,.18),(.10,.24),(0,.25)],c,z=z+.02,b=.012); box(.06,.06,.22,0,0,z+.25,"sun",.015); box(.17,.06,.06,0,0,z+.34,"sun",.015)
        if kind=="knight":
            def h(): loft([(.02,0,.18,.13),(-.04,0,.34,.125),(-.02,0,.52,.125),(.06,0,.62,.12)],c); loft([(.04,0,.62,.115),(.18,0,.54,.09),(.24,0,.49,.075)],c); [loft([(.0,s*.06,.70,.04),(-.02,s*.07,.82,.012)],c) for s in(-1,1)]
            mold(h,c,.014,5); loft([(.06,0,.76,.04,.05),(-.10,0,.68,.04,.06),(-.16,0,.48,.04,.06),(-.15,0,.30,.03,.04)],"coral"); ball(.02,.14,-.092,.63,"ink")
    place(f,x,y,.185,s=s)
def chess():
    "The smallest pawn has come dressed for a party."
    if PART!="knight":
        chessboard(); at=lambda i,j:((i-1.5)*Q8,(j-1.5)*Q8)
        man("king","belly",*at(1,2),1.12); man("rook","belly",*at(0,3)); man("queen","hull",*at(3,3),1.05); man("pawn","hull",*at(3,1)); man("pawn","belly",*at(0,1)); man("pawn","belly",*at(1,0),.86)
        x,y=at(1,0); cyl(.095,.22,x,y,.185+.86*.62,"coral",.008,r2=.012); ball(.04,x,y,.185+.86*.62+.23,"sun")
    if PART!="base": man("knight","hull",.5*Q8,-.5*Q8,1.12)
def noodles():
    "The bowl on the roof is only a sign. Probably."
    def f():
        box(1.60,.92,.10,0,.06,0,"stone",.03); box(1.42,.72,.62,0,.12,.09,"timber",.05); box(1.56,.34,.07,0,-.30,.70,"honey",.03)
        for x in(-.68,.68): cyl(.045,1.36,x,-.36,.09,"timberd",.01); cyl(.045,1.36,x,.42,.09,"timberd",.01)
        box(1.30,.05,.62,0,.40,.72,"lampy" if dark() else "cream",.02); box(1.44,.06,.10,0,.36,1.30,"timberd",.02)
        gable(1.86,1.36,.34,0,.02,1.40,"coral",.05,along="x"); box(.98,.62,.08,0,.02,1.62,"timber",.03)
        for i in range(4): sheet(lambda u,v:(-.63+.315*i+.30*u,-.375-.02*math.sin(math.pi*u),1.40-.30*v),"bluebell",8,8,.03); 
        for i in range(4): cyl(.055,.045,-.63+.315*i+.15,-.395,1.24,"belly",.01,axis="y")
        for x in(-.45,0,.45): lathe([(0,0),(.12,0),(.05,.04),(.05,.34),(.15,.36),(.15,.42),(0,.42)],"coral",x=x,y=-.74,b=.012)
        for x in(-.30,.12): lathe([(0,0),(.07,0),(.13,.10),(0,.10)],"belly",x=x,y=-.32,z=.77,b=.012); cyl(.10,.02,x,-.32,.86,"broth",0)
        lathe([(0,0),(.24,0),(.24,.06),(.46,.24),(.58,.50),(.59,.56),(.53,.56),(.50,.46),(0,.44)],"hull",z=1.70,b=.015); ring(.575,.035,0,0,2.17,"coral",axis="z"); cyl(.515,.02,0,0,2.18,"broth",0)
        random.seed(3)
        for i in range(9): a=i*.7; R=.30-.02*i; ring(R,.036,.05*math.cos(a*2),.05*math.sin(a*2),2.215+.006*i,"noodle",axis="z").scale=(1,.8,1)
        for s in(-1,1): cyl(.13,.05,.30,.16*s-.08,2.20,"belly",.02); 
        ball(.17,-.26,-.20,2.20,"belly",(1,.85,.55)); ball(.09,-.26,-.22,2.265,"duck",(1,1,.6))
        for t in(-.05,.06): rod((.16,-.02+t,2.60),(-.05+.98,.42+t*2.6,3.02),.026,"timberd")
        for k in range(5): tube([(.17+.028*k,-.03+.02*(k%2),2.62),(.14+.03*k,-.05,2.44),(.10+.04*k,-.06+.03*k,2.20)],.026,"noodle")
        for x in(-.80,.80): rod((x,-.56,1.44),(x,-.56,1.34),.012,"timberd"); ball(.165,x,-.56,1.16,"lantern",(1,1,1.12)); [cyl(.08,.04,x,-.56,h,"honey",.01) for h in(1.325,.965)]
    place(f,0,0,0,rot=14,s=.94)
def bookbus():
    "Every shelf is full, and an owl keeps watch."
    cs=("coral","mustard","mint","rose","belly","bluebell","sage","plum")
    def f():
        box(2.12,.90,.94,0,0,.22,"busblue",.14); box(2.14,.92,.10,0,0,.50,"belly",.03); box(2.02,.84,.08,0,0,1.13,"belly",.04)
        box(1.18,.05,.74,-.26,-.44,.30,"timber",.03); box(1.08,.05,.66,-.26,-.452,.34,"lampy" if dark() else "timberd",.01); random.seed(5)
        for r in(0,1):
            box(1.12,.16,.045,-.26,-.46,.33+.335*r,"timber",.01); x=-.78; k=r*3
            while x<.20: w=random.choice((.075,.095,.11)); h=random.uniform(.19,.265); o=box(w,.12,h,x+w/2,-.45,.372+.335*r,cs[k%8],.014); x+=w+.006; k+=1
        for i in range(7): o=box(.185,.36,.05,-.81+.185*i,-.60,1.06,"mustard" if i%2==0 else "belly",.02); o.rotation_euler[0]=.42; cyl(.092,.045,-.81+.185*i,-.765,.99,"mustard" if i%2==0 else "belly",.01,axis="y")
        box(.34,.05,.28,.62,-.44,.68,"glass",.03); box(.05,.66,.36,1.055,0,.62,"glass",.03)
        for x in(-.68,.68):
            for y in(-.38,.38): cyl(.20,.14,x,y,.20,"ink",.05,axis="y"); cyl(.10,.16,x,y,.20,"belly",.03,axis="y")
        for y in(-.28,.28): cyl(.07,.05,1.07,y,.38,"lampy",.015,axis="x")
        def book(c,x,y,z,w,rot): place(lambda:(box(w,w*.72,.15,0,0,0,c,.03),box(w*.96,w*.66,.095,w*.03,-w*.05,.028,"belly",.01)),x,y,z,rot)
        book("coral",-.30,.04,1.20,.86,8); book("mustard",-.26,.02,1.35,.74,-10); book("mint",-.32,.04,1.50,.80,16); book("plum",.60,.08,1.20,.56,-24)
        def owl(): ball(.17,0,0,.17,"timber",(1,.9,1.1)); ball(.155,0,0,.38,"timber",(1.1,.95,.9)); ball(.12,0,-.07,.15,"cream",(1,.7,1.1)); [cyl(.068,.05,s*.066,-.13,.40,"belly",.015,axis="y") for s in(-1,1)]; [ball(.033,s*.06,-.158,.40,"ink") for s in(-1,1)]; cyl(.026,.05,0,-.165,.35,"honey",.004,r2=.004,axis="y"); [loft([(s*.09,0,.48,.045),(s*.13,0,.56,.012)],"timber",n=20) for s in(-1,1)]
        place(owl,-.28,.0,1.64,36,1.05)
        for i in range(9): ball(.034,-.96+.24*i,-.42,1.175,"lampy")
    place(f,0,.06,0)

PART=None # which part of a guest is wanted: None is all of it, "base" is what stays when the rest moves
def part(f,p):
    def g():
        global PART
        PART=p
        try: f()
        finally: PART=None
    return g
GUESTS=dict(snowglobe=snowglobe,pipballoon=pipballoon,narwhal=narwhal,teapot=teapot,skywhale=skywhale,dino=dino,pirate=pirate,biplane=biplane,bigcat=bigcat,sub=sub,ufo=ufo,llamas=llamas,turtle=turtle,koi=koi,circus=circus,liner=liner,
  icecream=icecream,dragon=dragon,elephant=elephant,flamingo=flamingo,coaster=coaster,serpent=serpent,giantbot=giantbot,chess=chess,noodles=noodles,bookbus=bookbus)
GUESTS.update({"pirate-base":part(pirate,"base"),"pirate-flag":pirateflag,"ufo-base":part(ufo,"base"),"ufo-cow":beamcow,"dragon-base":part(dragon,"base"),"dragon-wings":part(dragon,"wings"),"dragon-fire":dragonfire,
  "coaster-base":part(coaster,"base"),"coaster-car":onecar,"chess-base":part(chess,"base"),"chess-knight":part(chess,"knight")})
# How wide the picture is and how high its middle sits. Sources/TownArt.swift has the same numbers. Parts share those of their guest.
SIZES=dict(snowglobe=(3.1,1.05),pipballoon=(3.4,.62),narwhal=(4.0,.45),teapot=(3.6,.9),skywhale=(4.1,.85),dino=(3.4,1.0),pirate=(3.9,1.2),biplane=(3.4,.82),bigcat=(3.2,.5),sub=(3.4,.7),ufo=(3.4,.82),llamas=(3.5,.95),
  turtle=(3.6,.75),koi=(3.8,.82),circus=(3.4,.92),liner=(4.6,.7),icecream=(3.6,1.05),dragon=(3.4,.95),elephant=(3.1,.95),flamingo=(3.2,.75),coaster=(3.8,.8),serpent=(4.2,.85),giantbot=(3.6,1.3),chess=(3.7,.42),noodles=(3.8,1.4),bookbus=(3.6,.95))
SIZES["coaster-car"]=(1.2,.15)
for k,f in GUESTS.items(): PIECES["guest-"+k]=ours(f); SPAN["guest-"+k],LOW["guest-"+k]=SIZES.get(k) or SIZES[k.split("-")[0]]; NOSNOW.add("guest-"+k)
