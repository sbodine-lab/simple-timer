"""Renders the pieces of the town.  blender -b -P Art/make-town.py -- [name ...]
Pieces that stay put come four times: day, night (~n, windows lit), snow (~s) and a snowy night (~sn).
Same camera as the icons. SPAN is how many units wide a picture is; Sources/Town.swift has the same numbers."""
import os, sys, math, glob
HERE=os.path.dirname(os.path.abspath(__file__))
src=open(os.path.join(HERE,"make-icons.py")).read()
exec(compile(src[:src.index("names=sys.argv")],"make-icons.py","exec"))
OUT=os.path.join(HERE,"town")
C.update(road=(.70,.69,.74), line=(.97,.96,.94), path=(.90,.87,.84), beach=(.97,.89,.74), foam=(.86,.96,.97), grass=(.72,.87,.62), pane=(.55,.76,.90), pane2=(.66,.84,.94), steel=(.80,.84,.90), warm=(1,.86,.55), pinkleaf=(1,.72,.76))
NIGHT=SNOW=False; TINT={}
GLOW=dict(glass=1.7, warm=3.2, honey=.9)
FAIRY=dict(lantern=(1,.18,.12), l0=(1,.25,.3), l1=(1,.72,.25), l2=(.3,.6,1), l3=(.4,.95,.5))
def mat(n):
    n=TINT.get(n,n)
    if n in mats: return mats[n]
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value=(*lin(C[n]),1); b.inputs["Roughness"].default_value=.2 if n in("glass","pane","pane2") else .5
    b.inputs["Coat Weight"].default_value=.2; b.inputs["Coat Roughness"].default_value=.3
    if NIGHT and n in GLOW: b.inputs["Emission Color"].default_value=(*lin((1,.80,.42)),1); b.inputs["Emission Strength"].default_value=GLOW[n]
    if n in FAIRY: b.inputs["Emission Color"].default_value=(*lin(FAIRY[n]),1); b.inputs["Emission Strength"].default_value=2.6 if NIGHT else .5
    if SNOW and n not in("glass","warm","line","foam","peach","deer","carrot","dark","coal") and n not in FAIRY: # snow lies on whatever faces up
        g=t.nodes.new("ShaderNodeNewGeometry"); s=t.nodes.new("ShaderNodeSeparateXYZ"); r=t.nodes.new("ShaderNodeMapRange"); x=t.nodes.new("ShaderNodeMix"); x.data_type="RGBA"
        r.inputs["From Min"].default_value=.42; r.inputs["From Max"].default_value=.62; r.inputs["To Max"].default_value=dict(road=.14,beach=.45,path=.6).get(n,.96)
        x.inputs[6].default_value=(*lin(C[n]),1); x.inputs[7].default_value=(.93,.96,1,1)
        t.links.new(g.outputs["Normal"],s.inputs[0]); t.links.new(s.outputs["Z"],r.inputs["Value"]); t.links.new(r.outputs[0],x.inputs[0]); t.links.new(x.outputs[2],b.inputs["Base Color"])
    mats[n]=m; return m

# ---- three sizes for each kind of work
def cottage():
    box(.95,.85,.56,c="cream"); gable(1.2,1.04,.56,z=.53,c="coral",b=.05); box(.16,.16,.36,.28,.18,.78,"white",.03)
    box(.24,.06,.4,-.18,-.42,0,"wood",.03); window(.22,-.42,.2,.22,.22); window(.475,0,.2,.26,.22,side=True)
    ball(.16,-.66,-.3,.13,"leaf"); ball(.12,-.5,-.46,.1,"leaf")
def villa():
    box(1.05,1.0,1.35,-.25,.05,0,"cream"); gable(1.28,1.2,.62,-.25,.05,1.32,"coral",.05); box(.75,.8,.72,.6,-.05,0,"white"); gable(.9,.98,.42,.6,-.05,.7,"coral",.05)
    box(.18,.18,.5,.02,.25,1.62,"white",.03); box(.28,.06,.5,-.25,-.45,0,"wood",.03)
    for x in(-.52,.02): window(x,-.45,.82,.24,.3)
    window(.6,-.45,.24,.34,.28); window(.975,-.05,.24,.32,.28,side=True); box(.5,.3,.06,-.25,-.58,.6,"white",.02)
    for x in(-.45,-.05): cyl(.03,.6,x,-.68,0,"white",.01)
    tree(-.88,-.55,1.05); ball(.14,.95,-.62,.12,"leaf")
def branch():
    box(1.35,1.05,.12,c="stone",b=.03); box(1.0,.75,.62,y=.05,z=.12,c="sand"); box(.24,.06,.42,y=-.33,z=.12,c="navy",b=.03)
    for x in(-.42,.42): cyl(.08,.62,x,-.4,.12,"white",.02); window(x*.62,-.33,.3,.16,.26)
    box(1.2,.98,.1,z=.73,c="white",b=.03); gable(1.2,.95,.34,z=.82,c="coral",b=.04); cyl(.1,.06,0,-.49,.94,"honey",.02,axis="y")
def panes(w,d,h,x,y,z,cols,rows):
    "Rows of windows on the two sides that can be seen. At night about two in three are lit."
    for r in range(rows):
        for i in range(cols):
            k=(r*7+i*5)%3; a="glass" if k else ("pane" if NIGHT else "pane2"); q=-w/2+(i+.5)*w/cols; zz=z+(r+.22)*h/rows
            box(w/cols*.62,.04,h/rows*.6,x+q,y-d/2,zz,a,.015); a="glass" if (k+r)%3 else ("pane" if NIGHT else "pane2")
            box(.04,d/cols*.62,h/rows*.6,x+w/2,y-d/2+(i+.5)*d/cols,zz,a,.015)
def hq():
    "Headquarters: columns at the door, glass all the way up."
    box(1.6,1.5,.14,c="stone",b=.03); box(1.3,1.2,.62,z=.13,c="sand",b=.04); box(.34,.06,.5,y=-.6,z=.13,c="navy",b=.03)
    for i in range(4): cyl(.07,.62,-.54+.36*i,-.68,.13,"white",.02)
    box(1.45,1.4,.1,z=.75,c="white",b=.03); box(1.02,.96,1.5,z=.84,c="steel",b=.05); panes(1.02,.96,1.46,0,0,.86,4,7)
    box(.78,.74,.62,z=2.33,c="steel",b=.05); panes(.78,.74,.58,0,0,2.35,3,3); box(.86,.82,.08,z=2.93,c="coral",b=.03); cyl(.02,.42,0,0,3.0,"white",.005); ball(.045,0,0,3.44,"warm")
def schoolhouse():
    box(1.1,.9,.64,c="coral"); gable(1.28,1.08,.5,z=.61,c="white",b=.05); box(.3,.3,.34,0,-.2,.95,"white",.03); cyl(.25,.26,0,-.2,1.28,"coral",.02,r2=.02)
    box(.26,.06,.42,y=-.45,c="wood",b=.03)
    for x in(-.36,.36): window(x,-.45,.24,.2,.24)
    window(.55,0,.22,.3,.24,side=True); ball(.13,.72,-.5,.11,"leaf")
def campus():
    box(1.9,.8,.82,y=.2,c="cream"); gable(2.02,.98,.42,y=.2,z=.8,c="coral",b=.05,along="x"); box(.62,.72,1.75,y=0,c="white"); box(.72,.82,.1,z=1.72,c="sand",b=.03)
    cyl(.5,.72,0,0,1.81,"coral",.02,r2=.02,n=4).rotation_euler[2]=math.pi/4; ball(.05,0,0,2.56,"honey")
    cyl(.19,.06,0,-.37,1.38,"honey",.02,axis="y"); cyl(.145,.08,0,-.375,1.38,"white",.02,axis="y"); rod((0,-.42,1.38),(0,-.42,1.48),.015,"dark"); rod((0,-.42,1.38),(.07,-.42,1.38),.015,"dark")
    box(.26,.06,.5,y=-.36,c="wood",b=.03); window(0,-.36,.72,.2,.3)
    for x in(-.74,-.46,.46,.74): window(x,-.2,.3,.17,.32)
    window(.95,.2,.3,.36,.32,side=True); tree(-.72,-.66,.85); tree(.74,-.66,.7)

# ---- the land
def ground():
    "One block: four plots, pavement and half of each road around it."
    box(5.4,5.4,.1,z=-.2,c="road",b=.002); box(4.62,4.62,.1,z=-.15,c="path",b=.05)
    for x in(-1.04,1.04):
        for y in(-1.04,1.04): box(1.96,1.96,.1,x,y,-.1,"grass",.05)
    for s in(-1,1):
        for i in range(6):
            q=-2.25+.9*i; box(.42,.035,.012,q,s*2.68,-.1,"line",0); box(.035,.42,.012,s*2.68,q,-.1,"line",0)
def slab(half,h,z,c,r):
    "A flat stone with very round corners."
    pts=[(math.cos(a)*r+sx*(half-r),math.sin(a)*r+sy*(half-r)) for sx,sy,a0 in((1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)) for a in [(a0+k/16)*math.pi/2 for k in range(17)]]
    n=len(pts); m=bpy.data.meshes.new("s"); m.from_pydata([(x,y,z) for x,y in pts]+[(x,y,z+h) for x,y in pts],[],[tuple(range(n,2*n)),tuple(reversed(range(n)))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)])
    o=bpy.data.objects.new("s",m); bpy.context.collection.objects.link(o); return finish(o,c,.06)
def oak(): cyl(.06,.36,0,0,0,"wood",.01); ball(.32,0,0,.62,"leaf",(1,1,1.1)); ball(.2,.17,-.12,.46,"leaf")
def pine():
    cyl(.05,.2,0,0,0,"wood",.01)
    for k in range(3): cyl(.34-.08*k,.42,0,0,.16+.25*k,"leaf",.02,r2=.02)
def lamp(): cyl(.035,.72,0,0,0,"navy",.008); cyl(.07,.04,0,0,0,"navy",.01); ball(.085,0,0,.78,"warm")
def site():
    "Where the next one is going up."
    box(1.35,1.2,.1,c="stone",b=.03); box(1.1,.06,.34,y=.45,z=.1,c="sand",b=.02); box(.06,.95,.26,x=-.52,z=.1,c="sand",b=.02); box(1.1,.06,.14,y=-.48,z=.1,c="sand",b=.02)
    box(.12,.12,1.75,.72,.62,0,"honey",.02); rod((-.75,.62,1.72),(1.05,.62,1.72),.045,"honey"); rod((.72,.62,2.02),(-.6,.62,1.74),.014,"dark"); rod((.72,.62,2.02),(1.0,.62,1.74),.014,"dark"); box(.12,.12,.34,.72,.62,1.72,"honey",.02)
    rod((-.5,.62,1.7),(-.5,.62,1.15),.01,"dark"); box(.3,.2,.16,-.5,.62,1.0,"coral",.03); box(.2,.22,.18,1.0,.62,1.55,"stone",.03)
def auto(c,turn):
    fs=[lambda: (box(.62,.3,.16,z=.07,c=c,b=.06), box(.34,.26,.15,x=-.03,z=.21,c="snow",b=.06), box(.3,.275,.08,x=-.03,z=.235,c="glass",b=.02), box(.03,.2,.05,x=.31,z=.12,c="warm",b=.01))]
    group([(fs[0],(0,0),1)]); e=[o for o in bpy.data.objects if o.type=="EMPTY"][-1]
    for x in(-.19,.19):
        for y in(-.15,.15): o=cyl(.075,.05,x,y,.075,"dark",.01,axis="y"); o.parent=e
    e.rotation_euler[2]=turn*math.pi/2
def boat():
    o=box(1.1,.42,.24,z=-.02,c="snow",b=.11); box(.86,.28,.05,z=.2,c="wood",b=.03); cyl(.022,1.25,.05,0,.2,"wood",.005)
    for v,c in (([(.09,0,1.38),(.09,0,.36),(.62,0,.36)],"coral"),([(.0,0,1.2),(.0,0,.36),(-.44,0,.36)],"snow")):
        m=bpy.data.meshes.new("s"); m.from_pydata([(x,y-.012,z) for x,y,z in v]+[(x,y+.012,z) for x,y,z in v],[],[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)]); o=bpy.data.objects.new("s",m); bpy.context.collection.objects.link(o); finish(o,c,0)
def whale():
    ball(.62,0,0,-.05,"bluebell",(1.25,.8,.62)); tube([(-.6,0,.0),(-.95,0,.1),(-1.12,0,.36)],.12,"bluebell")
    for s in(-1,1): ball(.2,-1.2,s*.2,.44,"bluebell",(.8,1.1,.3))
    for y in(-.42,): ball(.05,.42,y,.1,"snow")
    tube([(.1,0,.34),(.1,0,.6),(-.04,0,.78)],.035,"foam"); tube([(.1,0,.34),(.1,0,.6),(.26,0,.76)],.035,"foam")
def isle():
    slab(.98,.02,-.36,"foam",.95); slab(.8,.24,-.34,"beach",.78); group([(lighthouse,(0,.05),.72),(lambda: pine(),(-.5,-.2),.8)])
def rocket():
    slab(.98,.02,-.36,"foam",.95); slab(.8,.24,-.34,"beach",.78); cyl(.42,.1,0,0,-.1,"stone",.03)
def ship():
    cyl(.24,.9,0,0,.24,"snow",.03,r2=.2); cyl(.2,.42,0,0,1.13,"coral",.02,r2=.02); cyl(.09,.05,0,-.23,.82,"glass",.01,axis="y"); cyl(.12,.1,0,0,.14,"dark",.02,r2=.17)
    for a in(-.5,1.6,3.7): o=box(.3,.05,.34,.27*math.cos(a),.27*math.sin(a),.1,"coral",.02,a)
def blimp():
    ball(.5,0,0,1.1,"snow",(1.9,1,1)); ring(.5,.045,.0,0,1.1,"coral",axis="y").rotation_euler=(0,math.pi/2,0); box(.5,.24,.18,.05,0,.44,"coral",.05); box(.38,.255,.07,.05,0,.52,"glass",.02)
    for y,z in((0,.42),(0,-.42)): box(.34,.05,.34,-.82,y,1.1+z-.17,"coral",.03)
    box(.34,.7,.05,-.82,0,1.08,"coral",.02)
def cloud():
    for x,y,z,r in((0,0,.6,.42),(-.45,0,.5,.3),(.46,0,.52,.32),(.15,-.1,.8,.3),(-.8,0,.44,.18),(.82,0,.44,.2)): ball(r,x,y,z,"snow",(1.15,.8,.85))
# ---- Christmas. Always with snow on it.
C.update(holly=(.16,.52,.36), peach=(1,.80,.68), deer=(.66,.45,.32), carrot=(1,.56,.22))
LIGHTS=dict(l0=(1,.36,.40), l1=(1,.80,.36), l2=(.45,.72,1), l3=(.55,.92,.62)); C.update(LIGHTS)
def lights(r,z,n,turn,size,tilt=0):
    for i in range(n):
        a=turn+i*2*math.pi/n; ball(size,r*math.cos(a),r*math.sin(a),z+tilt*math.sin(a*2),f"l{i%4}")
def star(x,y,z,r):
    pts=[((r if i%2==0 else r*.45)*math.sin(i*math.pi/5),(r if i%2==0 else r*.45)*math.cos(i*math.pi/5)) for i in range(10)]
    m=bpy.data.meshes.new("s"); m.from_pydata([(0,-.07,0)]+[(a,0,b) for a,b in pts]+[(0,.07,0)],[],[(0,1+i,1+(i+1)%10) for i in range(10)]+[(11,1+(i+1)%10,1+i) for i in range(10)])
    o=bpy.data.objects.new("s",m); bpy.context.collection.objects.link(o); finish(o,"warm",0); o.location=(x,y,z); o.rotation_euler[2]=math.radians(25)
def gift(x,y,s,c,b,turn=0):
    group([(lambda:(box(s,s,s*.8,c=c,b=.03),box(s*1.04,s*.2,s*.82,c=b,b=.01),box(s*.2,s*1.04,s*.82,c=b,b=.01),ball(s*.17,-s*.13,0,s*.92,b),ball(s*.17,s*.13,0,s*.92,b)),(x,y),1)])
    [o for o in bpy.data.objects if o.type=="EMPTY"][-1].rotation_euler[2]=turn
def bigtree():
    cyl(.12,.3,0,0,0,"wood",.02)
    for k in range(4): cyl(.78-.16*k,.68,0,0,.22+.42*k,"holly",.03,r2=.04)
    for k in range(4): lights(.70-.16*k,.31+.42*k,10-2*k,.3+k*.5,.052)
    for k in range(3): lights(.50-.13*k,.56+.42*k,7-k,k*.8,.045)
    star(0,-.02,2.28,.2); gift(-.55,-.62,.3,"coral","snow",.3); gift(-.08,-.86,.24,"bluebell","honey",-.2); gift(.42,-.74,.34,"mint","coral",.15)
def litpine():
    cyl(.05,.2,0,0,0,"wood",.01)
    for k in range(3): cyl(.34-.08*k,.42,0,0,.16+.25*k,"leaf",.02,r2=.02)
    for k in range(3): lights(.31-.08*k,.215+.25*k,6-k,.4+k,.034)
def snowman():
    ball(.36,0,0,.3,"snow"); ball(.25,0,0,.78,"snow"); ball(.18,0,0,1.13,"snow")
    for x in(-.06,.06): ball(.024,x+.075,-.155,1.17,"dark")
    cyl(.035,.16,.085,-.24,1.10,"carrot",.004,r2=.006,axis="y").rotation_euler=(math.pi/2,0,math.radians(20))
    ring(.17,.05,0,0,.97,"coral",axis="z"); box(.09,.06,.24,.12,-.2,.74,"coral",.02)
    cyl(.2,.03,0,0,1.27,"navy",.01); cyl(.13,.2,0,0,1.29,"navy",.02)
    for z in(.72,.86): ball(.022,.06,-.24,z,"dark")
def reindeer(x,y):
    ball(.17,x,y,.42,"deer",(1.45,.85,.9)); 
    for dx in(-.15,.15):
        for dy in(-.08,.08): cyl(.028,.3,x+dx,y+dy,.05,"deer",.006)
    rod((x+.17,y,.48),(x+.3,y,.72),.055,"deer"); ball(.105,x+.35,y,.78,"deer",(1.25,.9,.9)); ball(.035,x+.48,y,.78,"coral")
    for s in(-1,1): rod((x+.3,y+s*.05,.86),(x+.24,y+s*.14,1.08),.016,"wood"); rod((x+.27,y+s*.1,.97),(x+.36,y+s*.16,1.05),.013,"wood")
    ring(.1,.022,x+.24,y,.6,"l1",axis="x")
def sleigh():
    "Santa and four reindeer, flying to the right."
    box(1.0,.56,.32,-1.45,0,.2,"coral",.1); box(.22,.56,.42,-1.88,0,.36,"coral",.09); box(1.04,.6,.05,-1.45,0,.5,"honey",.02)
    for s in(-.24,.24): tube([(-2.0,s,.06),(-1.4,s,.03),(-.9,s,.05),(-.68,s,.2),(-.78,s,.34)],.028,"honey")
    ball(.27,-1.38,0,.68,"coral",(1,1,1.05)); ring(.235,.04,-1.38,0,.55,"snow",axis="z"); ball(.17,-1.34,0,1.02,"peach"); ball(.15,-1.26,-.03,.93,"snow",(1,1.1,.95))
    cyl(.165,.32,-1.37,0,1.1,"coral",.02,r2=.03); ring(.16,.045,-1.36,0,1.12,"snow",axis="z"); ball(.06,-1.40,0,1.45,"snow")
    ball(.26,-1.78,0,.78,"mint",(1,.9,1)); gift(-1.62,.14,.01,"coral","snow")
    for x in(-.25,.75):
        for y in(-.24,.24): reindeer(x,y)
    for y in(-.24,.24): ball(.045,.75+.485,y,.78,"l0") # the two in front light the way
    for y in(-.24,.24): rod((-.95,y*.8,.46),(1.0,y,.5),.012,"wood")
# ---- The other holidays.
C.update(pumpkin=(1,.52,.16), stem=(.45,.60,.32), night=(.24,.20,.36), lantern=(.98,.22,.24))
def gourd(r,x=0,y=0,z=0,face=False):
    for i in range(9): a=i*2*math.pi/9; ball(r*.62,x+r*.46*math.cos(a),y+r*.46*math.sin(a),z+r*.72,"pumpkin",(1,1,1.16))
    ball(r*.8,x,y,z+r*.72,"pumpkin",(1,1,.8)); cyl(r*.12,r*.36,x,y,z+r*1.34,"stem",.02,r2=r*.09)
    if face:
        e=bpy.data.objects.new("e",None); bpy.context.collection.objects.link(e); e.location=(x,y,z+r*.72); before=set(bpy.data.objects)
        for sx in(-1,1): o=cyl(r*.17,r*.5,sx*r*.36,-r*.84,r*.22,"warm",.01,axis="y",n=3); o.rotation_euler=(math.pi/2,0,0)
        for k in range(5): box(r*.17,r*.4,r*.15,(k-2)*r*.2,-r*.86+abs(k-2)*r*.05,-r*.40+abs(k-2)*r*.07,"warm",.01)
        for o in set(bpy.data.objects)-before: o.parent=e
        e.rotation_euler[2]=math.radians(30)
def pumpkin(): gourd(.62,0,0,0,True); gourd(.32,-.78,-.42,0,True); gourd(.25,.66,-.62,0)
def harvest():
    o=cyl(.42,.8,0,.2,.42,"honey",.06,axis="x"); gourd(.42,-.45,-.45,0); gourd(.28,.32,-.62,0); gourd(.22,.05,.15,.82)
def ghost():
    ball(.3,0,0,.95,"snow"); cyl(.36,.62,0,0,.33,"snow",.02,r2=.3)
    for i in range(8): a=i*math.pi/4; ball(.115,.27*math.cos(a),.27*math.sin(a),.34,"snow",(1,1,1.25))
    for dx in(-.1,.1): ball(.05,dx*.87+.15,-dx*-.5-.26,.98,"dark",(1,1,1.5))
def bat():
    ball(.17,0,0,.9,"night",(1,.9,1.1))
    for s in(-1,1):
        cyl(.06,.13,s*.09,0,1.03,"night",.005,r2=.005); ball(.028,s*.06+.08,-.14,.94,"warm")
        m=bpy.data.meshes.new("w"); m.from_pydata([(s*.1,0,1.0),(s*.42,0,1.2),(s*.8,0,1.02),(s*.6,0,.86),(s*.42,0,.92),(s*.27,0,.78),(s*.1,0,.84)],[],[tuple(range(7))]); o=bpy.data.objects.new("w",m); bpy.context.collection.objects.link(o)
        q=o.modifiers.new("t","SOLIDIFY"); q.thickness=.05; q.offset=0; finish(o,"night",.01); o.rotation_euler[2]=math.radians(s*-12)
def heart():
    for s in(-1,1): o=ball(.33,s*.2,0,1.42,"coral",(1,.72,1.35)); o.rotation_euler[1]=math.radians(s*40)
    tube([(0,0,.98),(.03,0,.6),(-.03,0,.25)],.012,"snow"); ball(.045,0,0,.98,"coral")
def egg(x,y,r,c,b,turn=0):
    ball(r,x,y,r*1.18,c,(1,1,1.3)); ring(r*.965,r*.1,x,y,r*1.25,b,axis="z"); ring(r*.80,r*.08,x,y,r*1.86,b,axis="z")
def eggs():
    cyl(.62,.34,0,.12,0,"wood",.05,r2=.72); ring(.70,.06,0,.12,.34,"straw",axis="z")
    for x,y,c,b in((-.3,.05,"bluebell","snow"),(.3,.05,"coral","honey"),(0,.4,"mint","snow")):
        before=set(bpy.data.objects); egg(x,y,.24,c,b)
        for o in set(bpy.data.objects)-before: o.location.z+=.26
    egg(-.72,-.66,.2,"honey","snow"); egg(.62,-.76,.22,"bluebell","honey")
def lantern():
    for s in(-1,1): cyl(.045,1.75,s*.72,0,0,"wood",.01)
    box(1.75,.1,.09,z=1.72,c="wood",b=.03)
    for x,z,r in((-.42,1.18,.2),(0,1.02,.25),(.42,1.18,.2)):
        rod((x,0,z+r),(x,0,1.73),.01,"honey"); ball(r,x,0,z,"lantern",(1,1,.88)); cyl(r*.5,.05,x,0,z+r*.78,"honey",.01); cyl(r*.5,.05,x,0,z-r*.95,"honey",.01); rod((x,0,z-r*.95),(x,0,z-r*1.7),.02,"honey")
def skylantern(): ball(.2,0,0,.82,"lantern",(1,1,1.1)); cyl(.12,.05,0,0,.6,"honey",.01)
PIECES_Y=dict(pumpkin=pumpkin,harvest=harvest,ghost=ghost,bat=bat,heart=heart,eggs=eggs,lantern=lantern,skylantern=skylantern)
PIECES_X=dict(bigtree=bigtree,litpine=litpine,snowman=snowman,sleigh=sleigh,plot=plot)
def tinted(f,c):
    def g():
        TINT.update(coral=c); f()
    return g
C.update(slate=(.42,.55,.80), amber=(1,.70,.33))
PIECES=dict(cottage=cottage,home=home,villa=villa,branch=branch,bank=bank,hq=hq,schoolhouse=schoolhouse,school=school,campus=campus,tower=tower,hall=hall,lighthouse=lighthouse,shop=shop,cabin=cabin,balloon=balloon,wheel=wheel,castle=castle,library=library,gym=gym,studio=studio,lab=lab,
  flag=flag,ground=ground,oak=oak,pine=pine,lamp=lamp,site=site,boat=boat,whale=whale,isle=isle,rocket=rocket,ship=ship,blimp=blimp,cloud=cloud)
for n,c in(("b","slate"),("h","amber")):
    for k,f in(("cottage",cottage),("home",home),("villa",villa)): PIECES[f"{k}-{n}"]=tinted(f,c)
PIECES.update(PIECES_X); PIECES.update(PIECES_Y)
SPAN=dict(litpine=1.9,sleigh=4.6,bigtree=3.6)
more_town() # from buildings-more.py
def leafy(c):
    def g(): TINT.update(leaf=c); oak()
    return g
PIECES["oak-p"]=leafy("pinkleaf"); PIECES["oak-f"]=leafy("amber"); SPAN["oak-p"]=SPAN["oak-f"]=1.9
# Things that move, or only stand in one season, never have snow on them.
NOSNOW={"boat","whale","ship","blimp","cloud","lamp","oak-p","oak-f"}|{f"{k}{i}" for k in("car","taxi") for i in range(4)}
NOSNOW=set(NOSNOW)|set(PIECES_Y)
LOW={f"{k}{i}":.15 for k in("car","taxi") for i in range(4)} # where the middle of the picture is, for flat things
for i,c in enumerate(("coral","bluebell","honey","mint")): PIECES[f"car{i}"]=(lambda i=i: auto("coral",i)); PIECES[f"taxi{i}"]=(lambda i=i: auto("amber",i))
SPAN.update(hq=5.4,campus=4.2,villa=3.6,site=3.6,ground=7.8,oak=1.9,pine=1.9,lamp=1.9)
SPAN.update({f"car{i}":1.2 for i in range(4)}); SPAN.update({f"taxi{i}":1.2 for i in range(4)}); SPAN.update({"villa-b":3.6,"villa-h":3.6})
if os.path.exists(os.path.join(HERE,"town-worlds.py")): exec(compile(open(os.path.join(HERE,"town-worlds.py")).read(),"town-worlds.py","exec")) # the twelve worlds
for f in sorted(set(glob.glob(os.path.join(HERE,"town-*.py")))-{os.path.join(HERE,"town-worlds.py")}): exec(compile(open(f).read(),f,"exec"),dict(globals())) # more pieces, each file with names of its own
def render(full):
    global NIGHT,SNOW
    name,_,k=full.partition("~"); NIGHT="n" in k; SNOW="s" in k; TINT.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True); mats.clear(); s=bpy.context.scene; s.render.engine="CYCLES"
    p=bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type="METAL"; p.get_devices()
    for d in p.devices: d.use=d.type=="METAL"
    s.cycles.device="GPU"; s.cycles.samples=40; s.cycles.use_denoising=True; s.render.film_transparent=True; s.view_settings.view_transform="Standard"
    span=SPAN.get(name,3.1); px=int(span*(150 if name.startswith("ground") else 124)); px=max(px,220) ; px+=px%2
    s.render.resolution_x=s.render.resolution_y=px; s.render.image_settings.file_format="PNG"; s.render.image_settings.color_mode="RGBA"
    w=bpy.data.worlds.new("w"); s.world=w; w.use_nodes=True; bg=w.node_tree.nodes["Background"]
    bg.inputs[0].default_value=(.30,.38,.78,1) if NIGHT else (.94,.97,1,1) if SNOW else (1,.97,.95,1); bg.inputs[1].default_value=.30 if NIGHT else .62
    def area(loc,size,power,col):
        l=bpy.data.lights.new("a","AREA"); l.size=size; l.energy=power; l.color=col; o=bpy.data.objects.new("a",l); s.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector((0,0,.8))-Vector(loc)).to_track_quat("-Z","Y").to_euler()
    big=span>7
    if big: # one even light, so neighbouring blocks match
        l=bpy.data.lights.new("sun","SUN"); l.energy=.55 if NIGHT else 2.1; l.angle=.3; l.color=(.6,.7,1) if NIGHT else (1,.97,.92); o=bpy.data.objects.new("sun",l); s.collection.objects.link(o); o.rotation_euler=Vector((.45,.55,-1)).to_track_quat("-Z","Y").to_euler()
    else:
        k=.6 if NIGHT and name=="sleigh" else .2 if NIGHT else 1; blue=(.55,.65,1)
        area((-3.5,-4,6),3,285*k,blue if NIGHT else (1,.96,.9)); area((5,-2,3),4,90*k,blue if NIGHT else (.9,.94,1)); area((1,5,5),3,130*k,blue if NIGHT else (1,1,1))
    az,el=math.radians(30),math.radians(27); t=Vector((0,0,LOW.get(name,.82))); d=Vector((math.sin(az)*math.cos(el),-math.cos(az)*math.cos(el),math.sin(el)))
    c=bpy.data.cameras.new("c"); c.type="ORTHO"; c.ortho_scale=span; o=bpy.data.objects.new("c",c); s.collection.objects.link(o); o.location=t+d*20; o.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); s.camera=o
    PIECES[name](); s.render.filepath=os.path.join(OUT,full+".png"); bpy.ops.render.render(write_still=True)
args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
for n in args or [p+k for p in PIECES for k in(("~s","~sn") if p in PIECES_X else ("","~n") if p in NOSNOW else("","~n","~s","~sn"))]:
    if not args and os.path.exists(os.path.join(OUT,n+".png")): continue # carries on where it stopped
    render(n)
