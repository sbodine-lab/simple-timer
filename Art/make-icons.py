"""Renders the app's little 3D icons.  blender -b -P Art/make-icons.py -- [name ...]
Same camera and light for all, so any building can stand on the "plot" tile."""
import bpy, math, sys, os
from mathutils import Vector
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
C = dict(red=(.98,.2,.31), snow=(1,.995,.99), cream=(.98,.93,.86), white=(.97,.96,.94), coral=(1,.27,.34), rose=(1,.55,.55), sage=(.55,.74,.52), lawn=(.80,.90,.74), leaf=(.36,.62,.40),
         sky=(.52,.72,.86), glass=(.62,.80,.92), navy=(.22,.27,.40), honey=(1,.72,.28), wood=(.72,.47,.30), bark=(.72,.47,.30), sand=(.93,.84,.72), stone=(.86,.84,.82), dark=(.30,.24,.24))
mats = {}
def lin(c): return tuple(((x+.055)/1.055)**2.4 if x > .04 else x/12.92 for x in c)
def mat(n):
    if n not in mats:
        m = bpy.data.materials.new(n); m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*lin(C[n]), 1)
        b.inputs["Roughness"].default_value = .18 if n == "glass" else .42
        b.inputs["Coat Weight"].default_value = .25
        b.inputs["Coat Roughness"].default_value = .25
        mats[n] = m
    return mats[n]
def finish(o, c, bevel):
    o.data.materials.append(mat(c))
    if bevel:
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = 5; m.limit_method = "ANGLE"
    for p in o.data.polygons: p.use_smooth = True
    m = o.modifiers.new("w", "WEIGHTED_NORMAL"); m.keep_sharp = False
    return o
def box(w, d, h, x=0, y=0, z=0, c="cream", b=.05, rz=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z+h/2), rotation=(0,0,rz)); o = bpy.context.object
    o.scale = (w, d, h); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); return finish(o, c, min(b, w/2.1, d/2.1, h/2.1))
def cyl(r, h, x=0, y=0, z=0, c="cream", b=.03, r2=None, axis="z", n=64):
    rot = (math.pi/2,0,0) if axis == "y" else (0,math.pi/2,0) if axis == "x" else (0,0,0)
    loc = (x, y, z+h/2) if axis == "z" else (x, y, z)
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=h, location=loc, rotation=rot)
    return finish(bpy.context.object, c, b)
def ball(r, x=0, y=0, z=0, c="leaf", s=(1,1,1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=r, location=(x,y,z)); o = bpy.context.object; o.scale = s; return finish(o, c, 0)
def ring(R, r, x=0, y=0, z=0, c="coral", axis="y"):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=72, minor_segments=20, location=(x,y,z), rotation=(math.pi/2,0,0) if axis=="y" else (0,0,0))
    return finish(bpy.context.object, c, 0)
def gable(w, d, h, x=0, y=0, z=0, c="coral", b=.05, along="y"):
    "A roof whose ridge runs along y (its triangle faces you) or x."
    a = w/2; e = d/2
    v = [(-a,-e,0),(a,-e,0),(0,-e,h),(-a,e,0),(a,e,0),(0,e,h)] if along == "y" else [(-a,-e,0),(-a,e,0),(-a,0,h),(a,-e,0),(a,e,0),(a,0,h)]
    me = bpy.data.meshes.new("g"); me.from_pydata(v, [], [(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(0,2,5,3)]); me.update()
    o = bpy.data.objects.new("g", me); bpy.context.collection.objects.link(o); o.location = (x,y,z)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(); bpy.ops.object.mode_set(mode="OBJECT"); o.select_set(False)
    return finish(o, c, b)
def rod(a, b, r, c): 
    a, b = Vector(a), Vector(b); d = b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=r, depth=d.length, location=(a+b)/2); o = bpy.context.object
    o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); return finish(o, c, 0)
def tree(x, y, s=1): cyl(.05*s, .3*s, x, y, 0, "wood", .01); ball(.24*s, x, y, .46*s, "leaf", (1,1,1.12))
def window(x, y, z, w=.2, h=.26, c="glass", side=False):
    box(.05 if side else w, w if side else .05, h, x, y, z, c, .02)

def home(x=0, y=0, tr=True):
    box(1.15, 1.0, .8, x, y, 0, "cream"); gable(1.45, 1.22, .72, x, y, .76, "coral", .06)
    box(.2,.2,.5, x+.36, y+.2, 1.1, "white", .03)
    box(.28,.06,.5, x-.22, y-.5, 0, "wood", .03); window(x+.25, y-.5, .32, .26, .28); window(x+.575, y-.05, .3, .3, .3, side=True)
    cyl(.11,.05, x, y-.58, 1.03, "glass", .01, axis="y")
    if tr: tree(x-.82, y-.35, 1.05)
def bank():
    box(1.75,1.35,.13,c="stone",b=.03); box(1.6,1.2,.13,z=.12,c="white",b=.03)
    box(1.2,.85,.85,y=.1,z=.24,c="sand"); box(.3,.06,.55,y=-.33,z=.24,c="navy",b=.03)
    for i in range(4): cyl(.095,.85,-.6+.4*i,-.44,.24,"white",.02)
    box(1.62,1.2,.14,z=1.08,c="white",b=.03); gable(1.62,1.16,.5,z=1.21,c="coral",b=.05)
    cyl(.15,.07,0,-.6,1.4,"honey",.02,axis="y")
def school():
    box(1.75,.85,.78,y=.1,c="cream"); gable(1.9,1.02,.42,y=.1,z=.75,c="coral",b=.05,along="x")
    box(.6,.98,1.2,y=0,c="white"); gable(.76,1.12,.42,z=1.17,c="coral",b=.05)
    cyl(.17,.07,0,-.5,.96,"honey",.02,axis="y"); cyl(.125,.09,0,-.505,.96,"white",.02,axis="y")
    rod((0,-.56,.96),(0,-.56,1.04),.014,"dark"); rod((0,-.56,.96),(.06,-.56,.96),.014,"dark")
    box(.26,.06,.45,y=-.49,c="wood",b=.03)
    for x in (-.59,.59): window(x,-.33,.28,.28,.3)
    window(.875,.1,.28,.3,.3,side=True)
def tower():
    box(.95,.95,1.95,c="sky",b=.09); box(.7,.7,.12,z=1.93,c="stone",b=.03); box(1.15,1.15,.12,c="stone",b=.03)
    for r in range(5):
        for i in range(3): window(-.27+.27*i,-.475,.3+.32*r,.17,.2,"white" if (r*2+i)%5 else "honey"); window(.475,-.27+.27*i,.3+.32*r,.17,.2,"white" if (r+i*2)%4 else "honey",side=True)
def shop():
    box(1.45,1.05,1.0,c="cream"); box(1.55,1.15,.14,z=.98,c="sand",b=.04)
    box(.3,.06,.55,-.42,-.52,0,"wood",.03); window(.22,-.52,.2,.7,.42)
    for i in range(6):
        o = box(.255,.42,.07,-.638+.255*i,-.68,.72,"coral" if i%2==0 else "white",.03); o.rotation_euler[0] = .5
    window(.725,.1,.35,.4,.35,side=True)
    ball(.17,.95,-.55,.17,"leaf")
def cabin():
    gable(1.55,1.35,1.6,c="wood",b=.05); gable(1.2,.06,1.2,y=-.67,z=.05,c="sand",b=.02)
    box(.28,.06,.48,y=-.7,c="coral",b=.03); cyl(.13,.05,0,-.72,.8,"glass",.01,axis="y")
    for x,y,s in ((-.92,-.1,1.1),(.9,-.3,.85)):
        cyl(.05,.2,x,y,0,"bark",.01)
        for k in range(3): cyl((.28-.06*k)*s,.36*s,x,y,(.16+.22*k)*s,"leaf",.02,r2=.02)
def lighthouse():
    cyl(.75,.16,c="stone",b=.05)
    for i in range(4): cyl(.44-.055*i,.36,z=.15+.355*i,c="white" if i%2 else "coral",b=.015,r2=.385-.055*i)
    cyl(.34,.07,z=1.57,c="white",b=.02); cyl(.17,.26,z=1.63,c="honey",b=.02); cyl(.27,.26,z=1.88,c="coral",b=.02,r2=.02); box(.2,.06,.34,0,-.43,.16,"navy",.03)
def hall():
    box(1.7,1.2,.14,c="stone",b=.03); box(1.45,.95,.72,z=.13,c="cream"); box(1.58,1.08,.1,z=.83,c="sand",b=.03)
    cyl(.46,.2,z=.92,c="white",b=.02); ball(.44,z=1.1,c="sage"); cyl(.07,.18,z=1.5,c="honey",b=.02)
    for i in range(5):
        if i != 2: window(-.52+.26*i,-.48,.25,.13,.42)
    box(.24,.06,.5,y=-.48,z=.13,c="wood",b=.03); window(.725,0,.3,.3,.35,side=True)
def cup():
    cyl(.8,.09,c="white",b=.04,r2=.86); cyl(.42,.85,z=.09,c="coral",b=.05,r2=.6); cyl(.53,.02,z=.935,c="wood",b=0)
    ring(.24,.07,.66,-.12,.55,"coral")
def balloon():
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=.72, location=(0,0,1.32)); o=bpy.context.object
    for v in o.data.vertices:
        if v.co.z<0: k=1+.55*(-v.co.z/.72)**2; v.co.z*=k; f=1-.35*(-v.co.z/(.72*1.55)); v.co.x*=f; v.co.y*=f
    finish(o,"coral",0); o.data.materials.append(mat("white")); o.data.materials.append(mat("honey"))
    for p in o.data.polygons:
        a=(math.atan2(p.center.y,p.center.x)+math.pi)/(2*math.pi); p.material_index=[0,1][int(a*12)%2]
    box(.34,.34,.26,z=0,c="wood",b=.05)
    for x in(-.14,.14):
        for y in(-.14,.14): rod((x,y,.2),(x*1.2,y*1.2,.5),.015,"dark")
def wheel():
    z=1.12
    for y in(-.2,.2):
        ring(.86,.045,0,y,z,"coral"); ring(.5,.025,0,y,z,"white")
        for i in range(8): a=i*math.pi/4; rod((0,y,z),(.86*math.cos(a),y,z+.86*math.sin(a)),.022,"white")
        for s in(-1,1): rod((0,y*1.5,z),(s*.6,y*1.7,.05),.05,"cream")
    cyl(.13,.75,0,0,z,"honey",.03,axis="y"); box(1.6,.85,.1,c="stone",b=.03)
    for i in range(8): a=i*math.pi/4+.0; box(.24,.26,.22,.86*math.cos(a),0,z+.86*math.sin(a)-.2,["sky","honey","sage","rose"][i%4],.06)
def castle():
    box(1.2,.9,.85,c="cream"); 
    for i in range(4): box(.17,.9,.14,-.45+.3*i,0,.84,"cream",.02)
    for x,y,h in((-.68,-.4,1.15),(.68,-.4,1.15),(0,.25,1.5)): cyl(.27,h,x,y,0,"white",.03); cyl(.36,.5,x,y,h-.01,"coral",.03,r2=.02); window(x,y-.27,h-.42,.12,.2,"navy")
    box(.34,.06,.42,y=-.45,c="wood",b=.03); cyl(.17,.06,0,-.45,.42,"wood",.02,axis="y")
def library():
    "Reading: a reading room with tall windows and a stack of books by the door."
    box(1.6,1.1,.12,c="stone",b=.03); box(1.4,.95,.95,z=.11,c="white"); box(1.52,1.07,.12,z=1.05,c="bluebell",b=.04); gable(1.52,1.07,.36,z=1.16,c="bluebell",b=.05)
    for x in(-.46,.46): window(x,-.48,.3,.2,.56)
    box(.3,.06,.56,y=-.48,z=.11,c="wood",b=.03); cyl(.15,.06,0,-.55,.86,"glass",.01,axis="y"); window(.705,0,.32,.36,.5,side=True)
    for i,(c,w) in enumerate((("coral",.46),("honey",.4),("sage",.44))): box(w,.32,.12,.98,-.42,i*.12,c,.03,rz=.15*(i-1))
def gym():
    "Fitness: a low hall with a glass front and a dumbbell on the roof."
    box(1.6,1.05,.12,c="stone",b=.03); box(1.45,.92,.8,z=.11,c="coral"); box(1.55,1.0,.1,z=.9,c="white",b=.03)
    window(-.24,-.47,.2,.82,.5); box(.3,.06,.56,.46,-.47,.11,"wood",.03); window(.735,0,.3,.5,.4,side=True)
    rod((-.42,0,1.18),(.42,0,1.18),.045,"dark")
    for x in(-.42,.42): cyl(.2,.13,x,0,1.18,"navy",.03,axis="x"); cyl(.14,.09,x*1.28,0,1.18,"navy",.03,axis="x")
    for x in(-.3,.3): box(.05,.05,.14,x,0,.99,"dark",.01)
def studio():
    "Music: a little studio with a round window and a big note on top."
    box(1.25,1.0,.95,c="plum"); box(1.35,1.1,.12,z=.93,c="white",b=.04)
    cyl(.24,.05,-.2,-.5,.5,"glass",.01,axis="y"); ring(.24,.04,-.2,-.52,.5,"white"); box(.28,.06,.5,.33,-.5,0,"wood",.03); window(.625,0,.35,.36,.34,side=True)
    ball(.2,-.1,0,1.25,"honey",(1.25,1,.9)); box(.07,.07,.78,.13,0,1.22,"honey",.02); box(.34,.07,.16,.27,0,1.86,"honey",.03,rz=0)
    ball(.16,.9,-.4,.15,"leaf")
def lab():
    "Coding and science: an observatory with its dome open to the sky."
    cyl(.72,.12,c="stone",b=.04); cyl(.6,.75,z=.11,c="white",b=.03); cyl(.66,.08,z=.84,c="sand",b=.02)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=.6, location=(0,0,.9)); o=bpy.context.object
    for v in o.data.vertices:
        if v.co.z<0: v.co.z=0
    finish(o,"sky",0); box(.2,1.24,.62,0,-.02,1.0,"navy",.03)
    rod((0,-.1,1.18),(.12,-.62,1.62),.08,"honey"); box(.28,.06,.46,.3,-.58,.11,"wood",.03); window(-.25,-.59,.38,.2,.2,"navy")
def plot(): box(2.0,2.0,.16,z=-.16,c="lawn",b=.07); box(2.0,2.0,.12,z=-.26,c="sand",b=.05)
def capsule(a, b, r, c):
    a, b = Vector(a), Vector(b); d = b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=r, depth=d.length, location=(a+b)/2, end_fill_type="NOTHING"); o = bpy.context.object
    o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); finish(o, c, 0); ball(r, *a, c); ball(r, *b, c)
def clock():
    "The app icon: one smooth coral stone and two hands. Nothing else."
    z=1.12; p=4.2; d=.34
    bpy.ops.mesh.primitive_uv_sphere_add(segments=192, ring_count=128, radius=1, location=(0,0,z), rotation=(math.pi/2,0,0)); o=bpy.context.object
    for v in o.data.vertices:
        t=math.acos(max(-1,min(1,v.co.z))); q=abs(math.sin(t))**(2/p); h=abs(math.cos(t))**(2/p)*d; k=math.hypot(v.co.x,v.co.y) or 1
        v.co=(v.co.x/k*q, v.co.y/k*q, h if v.co.z>=0 else -h)
    finish(o,"red",0)
    for deg,l in((0,.56),(122,.4)):
        a=math.radians(deg); capsule((0,-.38,z),(l*math.sin(a),-.38,z+l*math.cos(a)),.105,"snow")
def group(fs):
    for f,(x,y),s in fs:
        before=set(bpy.data.objects); f(); new=[o for o in bpy.data.objects if o not in before]
        e=bpy.data.objects.new("e",None); bpy.context.collection.objects.link(e)
        for o in new: o.parent=e
        e.location=(x,y,0); e.scale=(s,)*3
def day_light(): group([(lambda: home(tr=True),(.15,0),1.0)])
def day_medium(): group([(tower,(.55,.55),.72),(lambda: home(tr=False),(-.5,-.1),.72),(lambda: tree(0,0,1.0),(.45,-.6),.9)])
def day_heavy(): group([(tower,(.2,.75),.8),(bank,(-.72,.1),.6),(shop,(.75,-.1),.6),(lambda: home(tr=False),(-.05,-.75),.52)])
ALL = dict(home=home,bank=bank,school=school,tower=tower,shop=shop,cabin=cabin,lighthouse=lighthouse,hall=hall,cup=cup,balloon=balloon,wheel=wheel,castle=castle,plot=plot,library=library,gym=gym,studio=studio,lab=lab,clock=clock,light=day_light,medium=day_medium,heavy=day_heavy)

# ---- Pip: one smooth dot. No limbs, no mouth. Two eyes do all the talking, and four soft dots hint at a clock.
PZ=1.12
def dot(tone="coral"):
    "Warm light at the top melting into deep pink at the bottom, like something lit from inside."
    bpy.ops.mesh.primitive_uv_sphere_add(segments=160, ring_count=96, radius=1, location=(0,0,PZ)); o=bpy.context.object
    for q in o.data.polygons: q.use_smooth=True
    m=bpy.data.materials.new("dot"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value=.5; b.inputs["Coat Weight"].default_value=.18; b.inputs["Coat Roughness"].default_value=.35; b.inputs["Specular IOR Level"].default_value=.3
    g=t.nodes.new("ShaderNodeNewGeometry"); v=t.nodes.new("ShaderNodeVectorMath"); v.operation="DOT_PRODUCT"; v.inputs[1].default_value=(-.2,0,.46)
    a=t.nodes.new("ShaderNodeMath"); a.operation="ADD"; a.inputs[1].default_value=.5-PZ*.46; r=t.nodes.new("ShaderNodeValToRGB"); r.color_ramp.interpolation="B_SPLINE"
    stops=TONES[tone]; e=r.color_ramp.elements; e[0].position=0; e[0].color=(*lin(stops[0]),1); e[1].position=1; e[1].color=(*lin(stops[2]),1); n=e.new(.5); n.color=(*lin(stops[1]),1)
    t.links.new(g.outputs["Position"],v.inputs[0]); t.links.new(v.outputs["Value"],a.inputs[0]); t.links.new(a.outputs[0],r.inputs[0]); t.links.new(r.outputs[0],b.inputs["Base Color"])
    t.links.new(r.outputs[0],b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value=.16
    o.data.materials.append(m); return o
TONES=dict(coral=((.90,.07,.36),(1,.24,.34),(1,.55,.44)), gold=((.88,.44,.06),(.96,.63,.12),(.98,.75,.36)),
    sky=((.20,.36,.86),(.30,.58,.97),(.56,.82,1)), mint=((.05,.55,.50),(.20,.74,.62),(.56,.90,.72)), lilac=((.44,.26,.82),(.64,.46,.95),(.86,.70,1)), night=((.10,.12,.28),(.20,.24,.46),(.42,.46,.72)),
    rose=((.76,.26,.50),(.93,.47,.64),(1,.74,.80)), butter=((.69,.41,.08),(.88,.60,.18),(1,.82,.44)), forest=((.03,.20,.15),(.10,.38,.25),(.36,.62,.40)), cocoa=((.22,.11,.08),(.43,.25,.18),(.72,.51,.38)))
def front(x, z): return -math.sqrt(max(0,1-x*x-z*z))
def tube(pts, r, c):
    cu=bpy.data.curves.new("t","CURVE"); cu.dimensions="3D"; cu.bevel_depth=r; cu.bevel_resolution=8; cu.use_fill_caps=True
    sp=cu.splines.new("NURBS"); sp.points.add(len(pts)-1); sp.use_endpoint_u=True; sp.order_u=3; sp.resolution_u=24
    for q,(x,y,z) in zip(sp.points,pts): q.co=(x,y,z,1)
    o=bpy.data.objects.new("t",cu); bpy.context.collection.objects.link(o); cu.materials.append(mat(c)); ball(r,*pts[0],c); ball(r,*pts[-1],c); return o
def on(x, z, up=.0): return (x, front(x,z)-up, PZ+z)
def eyes(kind):
    "Just two eyes, a little below the middle. They carry every mood on their own."
    e=.27; d=-.095
    for s in (-1,1):
        x=s*e
        if kind=="open": tube([on(x,-.05+d),on(x,.06+d),on(x,.17+d)],.095,"snow")
        elif kind=="down": tube([on(x,-.10+d),on(x,-.045+d),on(x,.01+d)],.09,"snow")
        elif kind=="wide": tube([on(x+.02*s,.0+d),on(x+.02*s,.08+d),on(x+.02*s,.16+d)],.112,"snow")
        elif kind=="glad": tube([on(x-.125,.0+d),on(x-.07,.15+d),on(x+.07,.15+d),on(x+.125,.0+d)],.062,"snow")
        elif kind=="shut": tube([on(x-.115,.02+d),on(x-.05,-.055+d),on(x+.05,-.055+d),on(x+.115,.02+d)],.057,"snow")
        elif kind=="side": tube([on(x-.1+.035*s,-.05+d),on(x-.1,.04+d),on(x-.1-.035*s,.13+d)],.08,"snow")
        elif kind=="flat": # not buying it, and looking off to the side
            tube([on(x-.17,.045+d),on(x-.075,.045+d),on(x+.02,.045+d)],.07,"snow")
        elif kind=="strain": # > <
            tube([on(x+s*.10,.155+d),on(x+s*.06,.135+d),on(x-s*.10,.05+d),on(x+s*.06,-.035+d),on(x+s*.10,-.055+d)],.058,"snow")
def marks():
    "Twelve, three, six and nine: four soft see-through dots, so the eyes always come first."
    m=bpy.data.materials.new("mark"); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]
    for k,v in (("Base Color",(1,.93,.89,1)),("Emission Color",(1,.93,.89,1)),("Emission Strength",.35),("Roughness",.6),("Specular IOR Level",0),("Alpha",.6)): b.inputs[k].default_value=v
    for x,z in ((0,.8),(.8,0),(0,-.8),(-.8,0)):
        q=on(x,z); lift=(q[1]-front(.8,0))*math.tan(math.radians(6)) # level, as the camera sees it
        o=ball(.044,q[0],q[1]+.012,q[2]-lift,"snow"); o.data.materials.clear(); o.data.materials.append(m)
MOODS=dict(happy="open", hello="glad", work="down", rest="shut", cheer="glad", wait="side", wow="wide", doubt="flat", push="strain")
MARKS=False # True puts back the four soft dots at twelve, three, six and nine
def pip(mood, tone="coral"):
    dot(tone); eyes(MOODS[mood])
    if MARKS: marks()
def body(tone="coral"):
    "Pip with the eyes left out. They are pictures of their own, so they can blink and look around."
    dot(tone)
    if MARKS: marks()
def look(mood): dot().is_holdout=True; eyes(MOODS[mood])
def wear(name):
    "Only the thing itself: Pip hides what is behind, but is not drawn."
    dot().is_holdout=True; top=PZ+.89
    if name=="santa": # tipped over to one side, with its soft edge around Pip's head
        o=ring(.585,.125,0,-.02,top-.06,"snow",axis="z"); o.rotation_euler=(math.radians(8),math.radians(-4),0)
        pts=[(0,0,top-.10),(.02,0,top+.22),(.12,-.02,top+.42),(.30,-.05,top+.52),(.48,-.09,top+.46)]; rs=[.59,.42,.27,.155,.09]
        for (p,r0),(q,r1) in zip(zip(pts,rs),list(zip(pts,rs))[1:]): # one cone after another, rounded where they meet
            a_,b_=Vector(p),Vector(q); d=b_-a_
            bpy.ops.mesh.primitive_cone_add(vertices=64,radius1=r0,radius2=r1,depth=d.length,location=(a_+b_)/2,end_fill_type="NOTHING"); k=bpy.context.object
            k.rotation_mode="QUATERNION"; k.rotation_quaternion=d.to_track_quat("Z","Y"); finish(k,"red",0); ball(r1,*b_,"red")
        ball(.135,.56,-.11,top+.36,"snow")
    elif name=="witch":
        cyl(.86,.05,0,-.02,top-.04,"plum",.02); prev=None
        for (p,r0),(q,r1) in (((( 0,0,top-.03),.54),((.02,0,top+.26),.33)),(((.02,0,top+.26),.33),((.12,-.02,top+.50),.13)),(((.12,-.02,top+.50),.13),((.30,-.05,top+.60),.03))):
            a_,b_=Vector(p),Vector(q); d=b_-a_
            bpy.ops.mesh.primitive_cone_add(vertices=64,radius1=r0,radius2=r1,depth=d.length,location=(a_+b_)/2,end_fill_type="NOTHING"); k=bpy.context.object
            k.rotation_mode="QUATERNION"; k.rotation_quaternion=d.to_track_quat("Z","Y"); finish(k,"plum",0); ball(r1,*b_,"plum")
        cyl(.555,.11,0,0,top+.01,"honey",.015,r2=.50); box(.18,.05,.16,.0,-.55,top-.015,"snow",.03)
    elif name=="bunny":
        for s_ in (-1,1):
            o=ball(.17,s_*.27,.02,top+.30,"snow",(1,.6,2.5)); o.rotation_euler[1]=math.radians(s_*12)
            o=ball(.10,s_*.275,-.08,top+.30,"rose",(1,.5,2.7)); o.rotation_euler[1]=math.radians(s_*12)
    elif name=="hearts":
        z=PZ-.03
        for s_ in (-1,1):
            pts=[]
            for i in range(41): a=i*math.pi/20; pts.append((s_*.295+.0182*16*math.sin(a)**3,-1.05,z+.0182*(13*math.cos(a)-5*math.cos(2*a)-2*math.cos(3*a)-math.cos(4*a))+.05))
            tube(pts,.040,"honey")
        tube([(-.07,-1.05,z+.08),(0,-1.07,z+.10),(.07,-1.05,z+.08)],.027,"honey")
        for s_ in (-1,1): tube([(s_*.585,-1.0,z+.09),(s_*.78,-.85,z+.09),(s_*.98,-.35,z+.09)],.024,"honey")
WEAR="witch bunny hearts santa".split()
ALL.update({f"wear-{n}":(lambda n=n: wear(n)) for n in WEAR})
def garden():
    "A little tree in the corner of a plot, for a session that never wandered."
    tree(.8,-.8,.85)
def flag():
    "Planted on the other front corner, for a session that finished what it set out to."
    x,y=.5,-.86
    cyl(.03,.97,x,y,.02,"snow",.01); ball(.055,x,y,.99,"gold")
    m=bpy.data.meshes.new("f"); m.from_pydata([(x+.02,y-.03,.93),(x+.02,y-.03,.53),(x+.50,y-.03,.73),(x+.02,y+.03,.93),(x+.02,y+.03,.53),(x+.50,y+.03,.73)],[],[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)])
    o=bpy.data.objects.new("f",m); bpy.context.collection.objects.link(o); finish(o,"gold",.025)
def present():
    "Waits on the plot of the session that earns it."
    box(.72,.72,.56,c="coral",b=.05); box(.80,.80,.16,z=.5,c="coral",b=.04)
    box(.82,.17,.67,c="snow",b=.02); box(.17,.82,.67,c="snow",b=.02)
    for s_ in (-1,1): o=ring(.15,.05,s_*.15,0,.76,"snow"); o.scale=(1.1,1,.8); o.rotation_euler[2]=math.radians(20)
    ball(.08,0,0,.72,"snow")
def paper():
    "A folded newspaper leaning back a little, for a break. No name on it and no words."
    from mathutils import Matrix
    had=set(bpy.data.objects); C.setdefault("print",(.70,.63,.58))
    for i in range(3): box(1.5-.03*i,1.5-.02*i,.085,.015*i,.02*i,.095*i,"sand" if i<2 else "cream",.035)
    cyl(.14,1.46,-.74,0,.138,"cream",.03,axis="y")
    z=.272
    box(1.18,.24,.02,.04,.50,z,"ink",.008)
    box(.58,.50,.024,-.26,.03,z,"sky",.008)
    for i in range(3): box(.48,.085,.018,.39,.22-.19*i,z,"print",.006)
    for i in range(2): box(1.18 if i<1 else .78,.085,.018,.04 if i<1 else -.16,-.36-.19*i,z,"print",.006)
    m=Matrix.Translation((0,0,.62))@Matrix.Rotation(math.radians(20),4,"Z")@Matrix.Rotation(math.radians(46),4,"X")
    bpy.context.view_layer.update()
    for o in set(bpy.data.objects)-had: o.matrix_world=m@o.matrix_world
def head(): # the app icon
    pip("happy")
ALL.update(present=present, garden=garden, flag=flag, head=head, paper=paper)
ALL.update(library=library, gym=gym, studio=studio, lab=lab)
C.update(ink=(.23,.11,.15), blush=(1,.55,.58), gold=(1,.74,.22), bluebell=(.36,.5,.86), mint=(.45,.76,.66), plum=(.42,.26,.5), straw=(.95,.8,.52), coal=(.2,.2,.24))
ALL.update({f"pip-{m}":(lambda m=m: pip(m)) for m in MOODS})
ALL.update({f"gold-{m}":(lambda m=m: pip(m,"gold")) for m in MOODS})
ALL.update({"pip-body":body, "gold-body":lambda: body("gold"), **{f"tone-{t}-body":(lambda t=t: body(t)) for t in ("sky","mint","lilac","night","rose","butter","forest","cocoa")}}); ALL.update({f"eyes-{m}":(lambda m=m: look(m)) for m in MOODS})

import glob
for f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "things-*.py"))): # each has a dict THINGS, name -> function
    g=dict(globals()); exec(compile(open(f).read(), f, "exec"), g); ALL.update(g["THINGS"])
def shade(path):
    "A breath of shade around his eyes, as if they stood out a little. White on butter, gold or mint reads much better with it."
    import numpy as np
    im=bpy.data.images.load(path); im.colorspace_settings.name="Non-Color"; w,h=im.size; p=np.array(im.pixels[:],np.float32).reshape(h,w,4); a=p[:,:,3]; s=w/640; d=a.copy()
    for k in range(1,round(4*s)+1):
        for x,y in ((k,0),(-k,0),(0,k),(0,-k),(round(.7*k),round(.7*k)),(-round(.7*k),round(.7*k)),(round(.7*k),-round(.7*k)),(-round(.7*k),-round(.7*k))): d=np.maximum(d,np.roll(a,(y,x),(0,1)))
    g=np.exp(-.5*(np.arange(-round(18*s),round(18*s)+1)/(6*s))**2); g/=g.sum()
    for ax in (0,1): d=np.apply_along_axis(lambda v: np.convolve(v,g,"same"),ax,d)
    d*=.35; o=a+d*(1-a); c=(p[:,:,:3]*a[:,:,None]+np.array((.27,.12,.08))*(d*(1-a))[:,:,None])/np.maximum(o,1e-4)[:,:,None]
    im.pixels.foreach_set(np.dstack((c*(o>.002)[:,:,None],o*(o>.002))).astype(np.float32).ravel()); im.filepath_raw=path; im.file_format="PNG"; im.save()
def frontal(n): return n in ("clock","head") or n.split("-")[0] in ("pip","gold","wear","eyes","tone","ball")
def scene(name):
    bpy.ops.wm.read_factory_settings(use_empty=True); mats.clear()
    s=bpy.context.scene; s.render.engine="CYCLES"
    p=bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type="METAL"; p.get_devices()
    for d in p.devices: d.use = d.type=="METAL"
    s.cycles.device="GPU"; s.cycles.samples=96 if name=="clock" else 64 if frontal(name) else 48; s.cycles.use_denoising=True
    s.render.film_transparent=True; s.view_settings.view_transform="Standard"
    s.render.resolution_x=s.render.resolution_y=1024 if name in ("clock","head") else 640 if frontal(name) else 384; s.render.image_settings.file_format="PNG"; s.render.image_settings.color_mode="RGBA"
    w=bpy.data.worlds.new("w"); s.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(1,.97,.95,1); w.node_tree.nodes["Background"].inputs[1].default_value=.62
    def area(loc,size,power,col=(1,1,1)):
        l=bpy.data.lights.new("a","AREA"); l.size=size; l.energy=power; l.color=col; o=bpy.data.objects.new("a",l); s.collection.objects.link(o); o.location=loc
        o.rotation_euler=(Vector((0,0,.8))-Vector(loc)).to_track_quat("-Z","Y").to_euler()
    area((-3.5,-4,6),3,285,(1,.96,.9)); area((5,-2,3),4,90,(.9,.94,1)); area((1,5,5),3,130)
    if frontal(name): # softer all round, brighter from the front, so the curve shows
        w.node_tree.nodes["Background"].inputs[1].default_value=.5; area((-1.5,-5,5),4,260,(1,.97,.95))
    facing = frontal(name)
    az,el=math.radians(0 if facing else 30),math.radians(6 if facing else 27)
    t=Vector((0,0,PZ+.3 if facing and name not in ("clock","head") else 1.12 if facing else .82)); d=Vector((math.sin(az)*math.cos(el),-math.cos(az)*math.cos(el),math.sin(el)))
    c=bpy.data.cameras.new("c"); c.type="ORTHO"; c.ortho_scale=2.6 if name in ("clock","head") else 2.9 if facing else 3.1; o=bpy.data.objects.new("c",c); s.collection.objects.link(o); o.location=t+d*12; o.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); s.camera=o
    ALL[name]()
    s.render.filepath=os.path.join(OUT,name+".png"); bpy.ops.render.render(write_still=True)
    if name.startswith("eyes-"): shade(s.render.filepath)
more=os.path.join(os.path.dirname(os.path.abspath(__file__)),"buildings-more.py"); exec(compile(open(more).read(),more,"exec")) # more buildings, landmarks, grand ones and colors
names=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
for n in names or ALL: scene(n)
