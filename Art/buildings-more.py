"""Seven more buildings, five more landmarks, the grand ones and the other colors.
make-icons.py loads this for the icons, and make-town.py for the town, so both show the same thing.
Everything stays on its own plot: about one unit to each side of the middle."""
import bmesh
C.update(gold=(1,.74,.22), bluebell=(.36,.5,.86), mint=(.45,.76,.66), plum=(.42,.26,.5), peach=(1,.80,.68), straw=(.95,.8,.52), foam=(.86,.96,.97), steel=(.80,.84,.90), warm=(1,.86,.55), # as in the other two files
    butter=(1,.89,.66), brick=(.88,.56,.45), cocoa=(.50,.33,.27), water=(.50,.78,.92), turf=(.52,.76,.47), soil=(.47,.33,.27),
    slate=(.42,.55,.80), amber=(1,.70,.33), blossom=(.96,.62,.62), mauve=(.60,.46,.70), moss=(.47,.66,.47), haze=(.72,.80,.93), fern=(.68,.82,.66), apricot=(1,.81,.55), beat=(1,.27,.34), # roofs, and walls that are one color all over
    wsage=(.85,.91,.81), wblue=(.84,.90,.97), whoney=(1,.92,.76), wrose=(1,.89,.86), wplum=(.91,.86,.95)) # pale walls
TAU=2*math.pi

# ---- a few more ways to shape clay
def prism(pts, d, x=0, y=0, z=0, c="cream", b=.03, turn=0):
    "A flat outline (across, up) with some depth. It faces you. A quarter turn and it faces right."
    n=len(pts); m=bpy.data.meshes.new("p"); m.from_pydata([(p,-d/2,q) for p,q in pts]+[(p,d/2,q) for p,q in pts],[],[tuple(range(n)),tuple(reversed(range(n,2*n)))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)])
    k=bmesh.new(); k.from_mesh(m); bmesh.ops.recalc_face_normals(k,faces=k.faces); k.to_mesh(m); k.free()
    o=bpy.data.objects.new("p",m); bpy.context.collection.objects.link(o); o.location=(x,y,z); o.rotation_euler[2]=turn; return finish(o,c,b)
RIGHT=math.pi/2
def arch(w, h, r=None, n=28):
    "Straight sides and a round top."
    r=w/2 if r is None else r; return [(-w/2,0),(w/2,0)]+[(w/2*math.cos(a),h-r+r*math.sin(a)) for a in [math.pi*k/n for k in range(n+1)]]
def heartline(s, n=56): return [(s*16*math.sin(a)**3/17, s*(13*math.cos(a)-5*math.cos(2*a)-2*math.cos(3*a)-math.cos(4*a)+17)/17) for a in [TAU*k/n for k in range(n)]]
def cog(r, t=8): return [(q*math.cos(a),q*math.sin(a)) for k in range(t) for q,a in ((r*.76,(k-.30)*TAU/t),(r,(k-.19)*TAU/t),(r,(k+.19)*TAU/t),(r*.76,(k+.30)*TAU/t))]
def starline(r, q=.5): return [((r if k%2==0 else r*q)*math.sin(k*math.pi/5),(r if k%2==0 else r*q)*math.cos(k*math.pi/5)) for k in range(10)]
def dome(r, x=0, y=0, z=0, c="sage", tall=1.0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64,ring_count=32,radius=r,location=(x,y,z)); o=bpy.context.object
    for v in o.data.vertices: v.co.z=max(0,v.co.z)*tall
    return finish(o,c,0)
def bowl(prof, x=0, y=0, z=0, c="stone", sx=1, sy=1, lean=0, n=96):
    "An outline (out, up) turned all the way round. With lean, the back stands higher than the front."
    k=len(prof); m=bpy.data.meshes.new("b"); v=[]
    for i in range(n):
        a=TAU*i/n; f=1+lean*math.sin(a)
        for r,h in prof: v.append((r*math.cos(a)*sx,r*math.sin(a)*sy,h*f))
    m.from_pydata(v,[],[(i*k+j,((i+1)%n)*k+j,((i+1)%n)*k+j+1,i*k+j+1) for i in range(n) for j in range(k-1)])
    q=bmesh.new(); q.from_mesh(m); bmesh.ops.remove_doubles(q,verts=q.verts,dist=1e-5); bmesh.ops.recalc_face_normals(q,faces=q.faces); q.to_mesh(m); q.free()
    o=bpy.data.objects.new("b",m); bpy.context.collection.objects.link(o); o.location=(x,y,z); return finish(o,c,.015)
def bush(r, x, y, c="leaf"): return ball(r,x,y,r*.85,c)
def see(o, night=.55):
    "Turns something into clear glass with a pale far side. At night the light inside shows, and snow stays lying on top."
    dark,snowy=globals().get("NIGHT",False),globals().get("SNOW",False)
    if "clear" not in mats:
        m=bpy.data.materials.new("clear"); m.use_nodes=True; t=m.node_tree; b=t.nodes["Principled BSDF"]; new=t.nodes.new; link=t.links.new
        def calc(op,p,q): k=new("ShaderNodeMath"); k.operation=op; link(p,k.inputs[0]); link(q,k.inputs[1]) if hasattr(q,"node") else setattr(k.inputs[1],"default_value",q); return k.outputs[0]
        b.inputs["Base Color"].default_value=(*lin((.80,.94,.97)),1); b.inputs["Roughness"].default_value=.12
        g=new("ShaderNodeNewGeometry"); far=calc("MULTIPLY",g.outputs["Backfacing"],new("ShaderNodeLightPath").outputs["Is Camera Ray"]); solid=calc("MAXIMUM",far,.16)
        if dark: b.inputs["Emission Color"].default_value=(*lin((1,.84,.48)),1); b.inputs["Emission Strength"].default_value=night
        if snowy:
            n=new("ShaderNodeSeparateXYZ"); link(g.outputs["Normal"],n.inputs[0]); f=new("ShaderNodeMapRange"); f.inputs["From Min"].default_value=.78; f.inputs["From Max"].default_value=.90; link(n.outputs["Z"],f.inputs["Value"])
            x=new("ShaderNodeMix"); x.data_type="RGBA"; x.inputs[6].default_value=(*lin((.80,.94,.97)),1); x.inputs[7].default_value=(.93,.96,1,1); link(f.outputs[0],x.inputs[0]); link(x.outputs[2],b.inputs["Base Color"])
            solid=calc("MAXIMUM",solid,f.outputs[0])
            if dark: link(calc("MULTIPLY",calc("SUBTRACT",calc("ADD",f.outputs[0],0),1.0),-night),b.inputs["Emission Strength"])
        link(solid,b.inputs["Alpha"]); mats["clear"]=m
    o.data.materials.clear(); o.data.materials.append(mats["clear"]); return o
def parasol(x, y, s=1, c="coral", z=.09):
    cyl(.024*s,.62*s,x,y,z,"white",.005); cyl(.36*s,.2*s,x,y,z+.5*s,c,.012,r2=.03*s,n=10); ball(.035*s,x,y,z+.71*s,"white"); cyl(.17*s,.04*s,x,y,z+.22*s,"white",.01)
def pot(x, y, c="coral", s=1, z=0): cyl(.075*s,.13*s,x,y,z,"brick",.012,r2=.10*s); ball(.125*s,x,y,z+.21*s,"leaf"); ball(.05*s,x-.03*s,y-.09*s,z+.27*s,c)

# ---- seven more kinds of work
def bigcup(x, y, z, s, c="coral"):
    cyl(.40*s,.05*s,x,y,z,"white",.02,r2=.45*s); cyl(.22*s,.46*s,x,y,z+.04*s,c,.03*s,r2=.34*s); cyl(.29*s,.012,x,y,z+.495*s,indoors("cocoa"),0)
    o=ring(.135*s,.042*s,x+.30*s*.94,y+.30*s*.34,z+.29*s,c); o.rotation_euler[2]=math.radians(20)
    for k,(dx,h) in enumerate(((-.09,.0),(.10,.05))): tube([(x+dx*s,y,z+(.62+h)*s),(x+(dx+.07)*s,y,z+(.72+h)*s),(x+(dx-.06)*s,y,z+(.84+h)*s),(x+(dx+.02)*s,y,z+(.95+h)*s)],.032*s,"white")
def awning(w, x, y, z, c="coral", d=.30, n=5):
    "One soft piece of cloth with a scalloped edge."
    o=box(w,d,.06,x,y-d*.42,z,c,.025); o.rotation_euler[0]=.42
    for i in range(n): cyl(w/n/2*.98,.045,x-w/2+(i+.5)*w/n,y-d*.86,z-.055,c if i%2==0 else "white",.012,axis="y",n=32)
def cafe():
    "A cup of coffee on the roof, and a table outside."
    box(1.6,1.35,.1,y=.05,c="stone",b=.03); box(1.26,.98,.68,-.08,.14,.09,"butter",.08); box(1.38,1.10,.12,-.08,.14,.75,"white",.04)
    box(.26,.06,.50,-.48,-.35,.09,"wood",.03); window(.12,-.35,.24,.64,.34); awning(.84,.12,-.35,.62,"sage"); window(.55,.16,.26,.44,.32,side=True)
    bigcup(-.10,.12,.865,1.42); parasol(.54,-.55,.84,"coral")
def ribs(w, h, y0, y1, n, z, spring, r=.026):
    "The white bones of a glass roof: arches one behind the other and a few long bars."
    line=[(w/2*math.cos(a),z+spring+(h-spring)*math.sin(a)) for a in [math.pi*k/16 for k in range(17)]]
    for i in range(n): y=y0+(y1-y0)*i/(n-1); tube([(w/2,y,z)]+[(p,y,q) for p,q in line]+[(-w/2,y,z)],r*1.5 if i in(0,n-1) else r,"white")
    for k in (0,4,8,12,16): p,q=line[k]; rod((p,y0,q),(p,y1,q),r*(1.3 if k in(0,8,16) else 1),"white")
def indoors(c):
    "The same color where no snow falls."
    n=c+" indoors"; was=globals().get("SNOW",False); C[n]=C[c]; globals().update(SNOW=False); mat(n); globals().update(SNOW=was); return n
def plants(spots):
    for x,y,z,r,c in spots: ball(r,x,y,z,indoors(c))
def greenhouse():
    "A round glass roof with things growing under it."
    box(1.5,1.9,.1,y=-.06,c="stone",b=.03); box(1.26,1.5,.22,z=.09,c="white",b=.03); box(1.12,1.36,.04,z=.30,c=indoors("soil"),b=.01)
    plants([(-.3,-.42,.50,.2,"leaf"),(.02,-.12,.62,.27,"sage"),(.33,-.4,.46,.15,"leaf"),(-.3,.2,.60,.25,"leaf"),(.32,.12,.56,.22,"leaf"),(.05,.45,.6,.25,"sage"),(-.22,-.56,.56,.075,"coral"),(-.38,-.52,.62,.06,"rose"),(.36,-.52,.53,.07,"honey"),(.40,-.02,.72,.07,"coral"),(.30,.2,.80,.065,"rose")])
    see(prism([(p,q) for p,q in arch(1.2,.92,.60)],1.44,0,0,.31,"glass",0)); ribs(1.2,.92,-.72,.72,5,.31,.32)
    box(.36,.05,.62,0,-.76,.1,"white",.03); box(.27,.04,.52,0,-.785,.12,"glass",.02); pot(.58,-.86,"coral",1.0,.09); pot(-.58,-.86,"amber",.9,.09)
def storeys(x, y, w, z, rows, cols, h=.17, dz=.30, c="glass", ww=.15, side=False, skip=()):
    "Rows of the same window on the front, or on the right side."
    for r in range(rows):
        for i in range(cols):
            if (r,i) in skip: continue
            q=-w/2+(i+.5)*w/cols; window(x if side else x+q,y+q if side else y,z+r*dz,ww,h,c,side=side)
def hospital():
    "White and mint, with a big heart on top."
    box(1.86,1.3,.1,c="stone",b=.03); box(1.68,.82,.76,y=.12,z=.09,c="white",b=.05); box(1.76,.90,.09,y=.12,z=.83,c="mint",b=.03)
    box(.76,1.0,1.22,y=.04,z=.09,c="white",b=.05); box(.84,1.08,.1,y=.04,z=1.29,c="mint",b=.03)
    for s in(-1,1): storeys(s*.61,-.29,.44,.24,2,2,.17,.30,ww=.14)
    storeys(.84,.12,.7,.24,2,3,.17,.30,ww=.14,side=True); storeys(0,-.46,.62,.86,1,3,.2,ww=.14); storeys(.38,.04,.86,.98,1,3,.18,ww=.16,side=True)
    box(.42,.05,.44,0,-.46,.09,"glass",.03); box(.02,.03,.42,0,-.485,.10,"white",.005); box(.62,.34,.07,0,-.60,.58,"mint",.03)
    for x in(-.25,.25): cyl(.024,.5,x,-.72,.09,"white",.005)
    prism(heartline(.37),.2,0,-.1,1.40,"beat",.07); ball(.12,.72,-.48,.19,"leaf"); ball(.10,-.74,-.46,.17,"leaf")
def scales(x, y, z, s=1, c="honey"):
    cyl(.17*s,.06*s,x,y,z,c,.02); cyl(.042*s,.66*s,x,y,z,c,.01); ball(.075*s,x,y,z+.72*s,c); rod((x-.48*s,y,z+.60*s),(x+.48*s,y,z+.60*s),.036*s,c)
    for k in(-1,1):
        ball(.045*s,x+k*.48*s,y,z+.60*s,c); bowl([(0,-.13),(.10,-.115),(.175,-.06),(.20,0),(.17,0),(.0,-.03)],x+k*.48*s,y,z+.27*s,c,s,s).scale=(1,1,s)
        for a in(.3,2.4,4.5): rod((x+k*.48*s,y,z+.59*s),(x+k*.48*s+.185*s*math.cos(a),y+.185*s*math.sin(a),z+.27*s),.014*s,c)
def courthouse():
    "Wide steps, four columns, a flat roof and the scales."
    for i,(w,d) in enumerate(((1.86,1.62),(1.72,1.46),(1.58,1.30))): box(w,d,.1,y=.02,z=.095*i,c="stone" if i%2==0 else "white",b=.02)
    box(1.24,.82,.76,y=.16,z=.28,c="sand"); box(.28,.06,.52,y=-.26,z=.28,c="wood",b=.03)
    for x in(-.40,.40): window(x,-.26,.44,.17,.34)
    window(.62,.16,.44,.36,.34,side=True)
    for i in range(4): cyl(.085,.76,-.6+.4*i,-.46,.28,"white",.02); cyl(.115,.06,-.6+.4*i,-.46,.28,"white",.015); cyl(.115,.06,-.6+.4*i,-.46,.98,"white",.015)
    box(1.56,1.22,.16,y=.02,z=1.03,c="white",b=.03); box(1.40,1.06,.12,y=.02,z=1.18,c="slate",b=.03); box(.52,.46,.1,y=-.04,z=1.29,c="white",b=.03); scales(0,-.04,1.38,1.15)
def curtains(w, h, x, y, z, c="coral"):
    "Drawn open to both sides, under a round top."
    top=[(w/2*math.sin(a),h-w/2+w/2*math.cos(a)) for a in [RIGHT*k/12 for k in range(13)]]
    for s in(-1,1): prism([(s*p,q) for p,q in top]+[(s*w*.5,0),(s*w*.34,0),(s*w*.37,h*.22),(s*w*.31,h*.40),(s*w*.16,h*.56),(0,h*.64)],.07,x,y,z,c,.02)
    for i in range(5): ball(w*.10,x+(i-2)*w*.17,y-.015,z+h*(.72 if i%4 else .58),c,(1,.5,1.15))
def bulbs(w, h, x, y, z, n=13, r=.034, c="honey"):
    "Little lights along an arch."
    rr=w/2; legs=h-rr
    for k in range(n): a=math.pi*k/(n-1); ball(r,x+rr*math.cos(a),y,z+legs+rr*math.sin(a),c)
    for s in(-1,1):
        for q in(.25,.72): ball(r,x+s*rr,y,z+legs*q,c)
def theater():
    "A round front with the curtain open and a star on the stage."
    box(1.72,1.62,.1,c="stone",b=.03); box(1.24,1.0,.66,y=.26,z=.09,c="blossom",b=.05); box(1.34,1.1,.1,y=.26,z=.73,c="white",b=.03)
    prism(arch(1.44,1.5,.72),.30,0,-.32,.09,"white",.05); prism(arch(1.06,1.18,.53),.04,0,-.475,.13,"navy",.01)
    curtains(1.04,1.05,0,-.50,.2); bulbs(1.24,1.36,0,-.49,.12); box(1.12,.30,.12,0,-.60,.09,"wood",.03); prism(starline(.17),.07,0,-.56,.44,"honey",.015)
    window(.62,.36,.28,.50,.30,side=True); prism(starline(.29),.11,0,-.32,1.80,"honey",.02)
def mast(x, y, h, s=1, turn=0): cyl(.026*s,h,x,y,0,"white",.006); o=box(.26*s,.05,.17*s,x,y,h-.03,"white",.02,turn); o=box(.21*s,.03,.12*s,x+.03*math.sin(turn),y-.03*math.cos(turn),h-.005,"honey",.01,turn)
def stadium():
    "A bowl of seats around a green field, higher at the back."
    cyl(.95,.08,c="stone",b=.03).scale=(1,.92,1)
    bowl([(.80,.05),(.93,.44),(.90,.49),(.86,.49),(.86,.40)],c="white",sy=.92,lean=.42); bowl([(.875,.46),(.77,.36),(.77,.32),(.68,.27),(.68,.23),(.59,.18),(.59,.06)],c="coral",sy=.92,lean=.42)
    cyl(.60,.05,z=.05,c="turf",b=0).scale=(1,.92,1); box(.02,.98,.006,z=.10,c="white",b=0); ring(.15,.011,0,0,.102,"white",axis="z")
    for x,y,t in((-.70,.58,.45),(.70,.58,-.45)): mast(x,y,1.22,1.15,t)
    for i in range(-3,4): a=-math.pi/2+i*.33; o=box(.15,.05,.17,.845*math.cos(a),.845*.92*math.sin(a),.09,"glass",.02,a+math.pi/2)
def sawteeth(w, d, n, x, y, z, h, roof="slate"):
    t=w/n
    for i in range(n):
        q=x-w/2+t*(i+.5); prism([(-t/2,0),(t/2,0),(t/2,h),(t/2-.05,h)],d,q,y,z,roof,.02); box(.03,d*.84,h*.56,q+t/2,y,z+h*.22,"glass",.01)
def gearwheel(r, x, y, z, c="honey", turn=0): prism(cog(r),r*.42,x,y,z,c,.02,turn); cyl(r*.34,r*.5,x,y,z,"white",.02,axis="x" if turn else "y")
def workshop():
    "A roof like the teeth of a saw, a chimney and a wheel with teeth."
    box(1.72,1.3,.1,c="stone",b=.03); cyl(.13,1.62,-.52,.36,.1,"brick",.02,r2=.105); cyl(.135,.09,-.52,.36,1.52,"white",.02)
    box(1.5,1.06,.66,y=.02,z=.09,c="brick",b=.04); sawteeth(1.5,1.06,3,0,.02,.74,.40); box(1.54,1.10,.06,y=.02,z=.71,c="white",b=.02)
    box(.56,.06,.50,-.36,-.51,.09,"white",.03)
    for k in range(4): box(.48,.03,.085,-.36,-.545,.11+.11*k,"steel",.012)
    gearwheel(.23,.36,-.55,.42); window(.75,.02,.26,.56,.28,side=True); ball(.10,-.50,.36,1.74,"snow"); ball(.14,-.40,.38,1.90,"snow"); ball(.09,-.24,.38,2.03,"snow")

# ---- five more landmarks
def windmill():
    "Four big sails, for a day that kept turning."
    cyl(.80,.14,c="stone",b=.05); cyl(.50,1.22,z=.13,c="white",b=.03,r2=.33,n=48); cyl(.395,.07,z=1.32,c="sand",b=.02); dome(.36,0,0,1.38,"coral",1.0)
    box(.24,.06,.42,0,-.47,.13,"wood",.03); window(0,-.42,.80,.16,.2); cyl(.05,.36,0,-.40,1.44,"wood",.01,axis="y"); ball(.085,0,-.60,1.44,"honey")
    for k in range(4):
        a=k*RIGHT+math.radians(28); u=(math.sin(a),math.cos(a)); v=(math.cos(a),-math.sin(a)); at=lambda p,q: (u[0]*p+v[0]*q,1.44+u[1]*p+v[1]*q)
        rod((0,-.58,1.44),(at(.92,0)[0],-.58,at(.92,0)[1]),.026,"wood"); prism([at(.20,.02),at(.90,.02),at(.90,.25),at(.20,.20)],.035,0,-.58,0,"white" if k%2 else "coral",.012)
    ball(.12,.62,-.42,.22,"leaf"); ball(.09,-.60,-.44,.2,"leaf")
def fountain():
    "Two bowls and water that falls in soft arcs."
    cyl(.96,.09,c="stone",b=.03); bowl([(.80,.05),(.88,.10),(.88,.32),(.84,.36),(.76,.36),(.74,.30),(.74,.08)],c="white"); cyl(.76,.02,z=.25,c=indoors("water"),b=0)
    cyl(.20,.12,z=.22,c="white",b=.03); cyl(.10,.55,z=.3,c="white",b=.02,r2=.08); bowl([(.07,.74),(.30,.80),(.47,.94),(.47,.99),(.42,.99),(.36,.94)],c="white"); cyl(.42,.015,z=.945,c=indoors("water"),b=0)
    cyl(.06,.32,z=.9,c="white",b=.015); bowl([(.05,1.18),(.16,1.22),(.23,1.31),(.20,1.33),(.15,1.31)],c="white"); cyl(.19,.012,z=1.30,c=indoors("water"),b=0)
    for k in range(8): a=TAU*k/8+.2; q=lambda r,z: (r*math.cos(a),r*math.sin(a),z); tube([q(.43,.98),q(.54,1.04),q(.63,.80),q(.65,.26)],.026,"foam")
    for k in range(5): a=TAU*k/5+.5; q=lambda r,z: (r*math.cos(a),r*math.sin(a),z); tube([q(.03,1.32),q(.10,1.86),q(.30,1.72),q(.32,.95)],.026,"foam")
    tube([(0,0,1.3),(0,0,1.5),(0,0,1.72)],.036,"foam"); ball(.06,0,0,1.76,"foam")
    for k in range(10): a=TAU*(k+.5)/10; ball(.036,.89*math.cos(a),.89*math.sin(a),.25,"honey")
def horse(x, y, z, turn, c, s=1):
    e=bpy.data.objects.new("e",None); bpy.context.collection.objects.link(e); before=set(bpy.data.objects)
    ball(.12,0,0,0,c,(1.45,.8,.95)); rod((.12,0,.03),(.19,0,.20),.062,c); ball(.062,.19,0,.21,c); rod((.19,0,.21),(.29,0,.165),.046,c); ball(.052,.295,0,.16,c)
    for dy in(-.03,.03): cyl(.022,.07,.18,dy,.245,c,.004,r2=.006); ball(.011,.245,dy*1.55,.215,"dark")
    for k in range(4): ball(.034,.045+.035*k,0,.12+.05*k,"amber",(1,.7,1.1))
    tube([(-.16,0,.03),(-.24,0,.03),(-.27,0,-.10)],.028,"amber")
    for dx,q in((.11,.05),(-.11,-.05)):
        for dy in(-.055,.055): rod((dx,dy,-.05),(dx+q*(1.6 if dy<0 else .4),dy,-.19),.027,c)
    box(.12,.20,.05,-.01,0,.09,"coral",.02)
    for o in set(bpy.data.objects)-before: o.parent=e
    e.location=(x,y,z); e.rotation_euler[2]=turn; e.scale=(s,)*3
def cone(r, h, z, colors, n=16, x=0, y=0, over=.03):
    "A tent of stripes."
    m=bpy.data.meshes.new("c"); g=n*4; v=[(0,0,h)]+[(r*math.cos(TAU*k/g),r*math.sin(TAU*k/g),0) for k in range(g)]+[(r*.98*math.cos(TAU*k/g),r*.98*math.sin(TAU*k/g),-.10) for k in range(g)]
    f=[(0,1+k,1+(k+1)%g) for k in range(g)]+[(1+k,1+g+k,1+g+(k+1)%g,1+(k+1)%g) for k in range(g)]; m.from_pydata(v,[],f)
    o=bpy.data.objects.new("c",m); bpy.context.collection.objects.link(o); o.location=(x,y,z); finish(o,colors[0],0); o.modifiers.clear(); [o.data.materials.append(mat(c)) for c in colors[1:]]
    for i,p in enumerate(m.polygons): p.material_index=((i%g)//4)%len(colors); p.use_smooth=False
    return o
def carousel():
    "Horses going round under a striped roof."
    cyl(.95,.10,c="stone",b=.03); cyl(.88,.12,z=.09,c="coral",b=.03); cyl(.82,.03,z=.20,c="white",b=.01); cyl(.13,1.1,z=.2,c="honey",b=.02); cyl(.24,.14,z=.2,c="white",b=.02)
    for k in range(5):
        a=TAU*k/5-math.radians(62); x,y=.60*math.cos(a),.60*math.sin(a); cyl(.020,1.06,x,y,.22,"honey",.004); horse(x,y,.62+(.08 if k%2 else 0),a+RIGHT,("white","sky","sage","white","rose")[k],1.45)
    cone(.98,.52,1.36,("coral","white"),16)
    for k in range(16): a=TAU*(k+.5)/16; ball(.056,.955*math.cos(a),.955*math.sin(a),1.26,"honey" if k%2 else "white")
    ball(.085,0,0,1.92,"honey")
def treehouse():
    "A little house up in a big tree."
    cyl(.72,.06,c="turf",b=.025); cyl(.19,1.0,.04,.12,0,"wood",.02,r2=.13); rod((.04,.12,.55),(-.42,.10,1.0),.07,"wood"); rod((.04,.12,.6),(.45,.24,1.05),.065,"wood")
    for x,y,z,r,c in((-.50,.22,1.30,.42,"leaf"),(.52,.30,1.36,.44,"leaf"),(.05,.42,1.72,.50,"leaf"),(-.30,.10,1.70,.36,"sage"),(.50,.06,1.72,.32,"sage"),(-.72,-.02,1.12,.25,"leaf"),(.80,.10,1.12,.24,"leaf")): ball(r,x,y,z,c)
    box(.98,.80,.07,.0,-.26,.76,"wood",.02); box(.62,.50,.46,.0,-.22,.82,"butter",.03); gable(.84,.72,.36,.0,-.22,1.26,"coral",.04)
    box(.19,.05,.32,-.10,-.47,.83,"wood",.02); window(.16,-.47,.98,.15,.17); window(.31,-.22,.96,.18,.18,side=True); cyl(.065,.04,0,-.59,1.42,"glass",.01,axis="y")
    for x in(-.46,.46): cyl(.022,.20,x,-.62,.82,"wood",.005)
    rod((-.46,-.62,1.0),(-.28,-.62,1.0),.02,"wood"); rod((.02,-.62,1.0),(.46,-.62,1.0),.02,"wood"); cyl(.022,.20,.02,-.62,.82,"wood",.005)
    for x in(-.24,-.03): rod((x,-.86,.0),(x,-.64,.84),.024,"wood")
    for k in range(5): t=(k+.6)/5.4; rod((-.24,-.86+.22*t,.84*t),(-.03,-.86+.22*t,.84*t),.02,"wood")
    for x in(.42,.62): rod((x,.10,1.2),(x,-.02,.36),.012,"white")
    box(.28,.12,.035,.52,-.02,.34,"coral",.012); bush(.10,-.52,-.42)
def face(x, y, z, r, right=False):
    "A clock that says ten past ten."
    ax="x" if right else "y"; s=1 if right else -1; put=lambda d: (x+d,y) if right else (x,y-d)
    cyl(r,.07,*put(0),z,"honey",.02,axis=ax); cyl(r*.80,.09,*put(.008),z,"white",.02,axis=ax)
    for a,l in((math.radians(-55),.42),(math.radians(58),.60)):
        p,q=l*r*math.sin(a),l*r*math.cos(a); o=put(.062); rod((o[0],o[1],z),((o[0],o[1]+p,z+q) if right else (o[0]+p,o[1],z+q)),r*.075,"dark")
def clocktower():
    "Tall and narrow, with the time on every side."
    box(1.2,1.2,.1,c="stone",b=.03); box(.98,.98,.1,z=.09,c="white",b=.03); box(.72,.72,1.22,z=.18,c="sand",b=.05); box(.84,.84,.08,z=.82,c="white",b=.03)
    for sx in(-1,1):
        for sy in(-1,1): box(.13,.13,1.22,sx*.33,sy*.33,.18,"white",.03); cyl(.05,.24,sx*.28,sy*.28,1.46,"white",.012)
    box(.88,.88,.10,z=1.38,c="white",b=.03); face(0,-.38,1.13,.25); face(.38,0,1.13,.25,True)
    cyl(.17,.17,0,0,1.50,"honey",.03,r2=.10); box(.78,.78,.08,z=1.69,c="white",b=.03); o=cyl(.54,.58,0,0,1.76,"slate",.02,r2=.03,n=4); o.rotation_euler[2]=math.pi/4; ball(.06,0,0,2.37,"honey")
    box(.24,.05,.42,0,-.375,.18,"wood",.03); window(.37,0,.36,.18,.34,side=True)
MORE=dict(cafe=cafe,greenhouse=greenhouse,hospital=hospital,courthouse=courthouse,theater=theater,stadium=stadium,workshop=workshop, windmill=windmill,fountain=fountain,carousel=carousel,treehouse=treehouse,clocktower=clocktower)
ALL.update(MORE)

# ---- the grand ones, for long sessions
def put(f, x=0, y=0, z=0, s=1, turn=0):
    e=bpy.data.objects.new("e",None); bpy.context.collection.objects.link(e); before=set(bpy.data.objects); f()
    for o in set(bpy.data.objects)-before:
        if o.parent is None: o.parent=e
    e.location=(x,y,z); e.scale=(s,)*3; e.rotation_euler[2]=turn; return e
def flats(x, y, w, d, z, rows, front, right, dz=.32, gap=.86):
    "The tower's windows: white ones, and here and there one with the light on."
    for r in range(rows):
        for i in range(front): window(x+gap*w*((i+.5)/front-.5),y-d/2,z+dz*r,.17,.2,"white" if (r*2+i)%5 else "honey")
        for i in range(right): window(x+w/2,y+gap*d*((i+.5)/right-.5),z+dz*r,.17,.2,"white" if (r+i*2)%4 else "honey",side=True)
def tower_l():
    "Twice as many floors, and a lower house beside it with a garden on its roof."
    box(1.86,1.56,.12,c="stone",b=.03); box(.96,.96,2.42,-.38,.16,.1,"sky",.09); flats(-.38,.16,.96,.96,.32,7,3,3)
    box(.70,.70,.46,-.38,.16,2.48,"sky",.07); flats(-.38,.16,.70,.70,2.60,1,2,2); box(.52,.52,.1,-.38,.16,2.92,"stone",.03); cyl(.022,.34,-.38,.16,3.0,"white",.005); ball(.055,-.38,.16,3.36,"honey")
    box(.82,1.0,1.26,.46,.06,.1,"sky",.08); flats(.46,.06,.82,1.0,.32,3,2,3,.34); box(.86,1.04,.09,.46,.06,1.32,"white",.03)
    ball(.17,.30,.22,1.56,"leaf"); ball(.13,.62,.34,1.52,"leaf"); parasol(.56,-.16,.72,"coral",1.40); box(.30,.05,.40,-.38,-.33,.12,"navy",.02)
def stripes(w, x, y, z, n, s=1, right=False):
    "The shop's awning."
    for i in range(n):
        q=-w/2+(i+.5)*w/n; o=box(w/n*.99,.42*s,.07,(x+.17*s) if right else x+q,y+q if right else y-.17*s,z,"coral" if i%2==0 else "white",.03,RIGHT if right else 0); o.rotation_euler[0]=.5
def shop_l():
    "Two floors, awnings around the corner and a lower room next door."
    box(1.90,1.62,.08,c="stone",b=.03); box(1.16,1.12,.98,-.32,.18,.07,"cream"); box(1.24,1.20,.1,-.32,.18,1.03,"sand",.03); box(1.08,1.04,.76,-.32,.18,1.12,"cream"); box(1.24,1.20,.14,-.32,.18,1.86,"sand",.04)
    box(.66,.98,.88,.54,.12,.07,"cream"); box(.74,1.06,.12,.54,.12,.93,"sand",.04)
    box(.28,.06,.56,-.68,-.39,.08,"wood",.03); window(-.17,-.39,.24,.60,.42); stripes(1.14,-.32,-.40,.76,5); window(.54,-.37,.24,.42,.38); stripes(.62,.54,-.38,.72,3,.86); window(.87,.12,.30,.46,.36,side=True)
    for x in(-.62,-.02): window(x,-.34,1.32,.26,.34); box(.32,.10,.08,x,-.40,1.24,"wood",.02); [ball(.05,x-.09+.09*k,-.42,1.34,("coral","amber","coral")[k]) for k in range(3)]
    window(.22,.18,1.34,.34,.32,side=True); pot(.40,-.04,"coral",1.0,1.04); pot(.70,.30,"amber",1.1,1.04); ball(.14,.78,-.60,.2,"leaf")
def fir(x, y, s):
    cyl(.05,.2,x,y,0,"bark",.01)
    for k in range(3): cyl((.28-.06*k)*s,.36*s,x,y,(.16+.22*k)*s,"leaf",.02,r2=.02)
def cabin_l():
    "Two roofs that cross, a chimney and a porch."
    gable(1.34,1.42,1.98,-.26,.12,0,"wood",.05); gable(1.02,.06,1.50,-.26,-.60,.05,"sand",.02); gable(1.12,1.10,1.22,.42,.22,0,"wood",.05,along="x"); gable(.06,.82,.90,.985,.22,.05,"sand",.02,along="x")
    box(.24,.26,1.0,.44,.30,.98,"stone",.04); box(.30,.32,.08,.44,.30,1.94,"white",.02)
    box(.26,.06,.46,-.26,-.63,.08,"coral",.03); window(-.26,-.63,.66,.40,.20); cyl(.12,.05,-.26,-.65,1.08,"glass",.01,axis="y"); window(1.02,.22,.18,.30,.28,side=True)
    box(1.06,.32,.08,-.26,-.76,0,"sand",.02)
    for x in(-.74,-.50,-.02,.22): cyl(.022,.24,x,-.88,.07,"wood",.005)
    rod((-.74,-.88,.30),(-.50,-.88,.30),.022,"wood"); rod((-.02,-.88,.30),(.22,-.88,.30),.022,"wood"); fir(.68,-.62,.95); fir(-.92,-.42,1.15)
def library_l():
    "The reading room is two floors high now, with a wing to each side."
    box(1.92,1.50,.12,c="stone",b=.03); box(1.02,1.10,1.46,0,.08,.11,"white"); box(1.16,1.24,.12,0,.08,1.55,"bluebell",.04); gable(1.16,1.24,.42,0,.08,1.66,"bluebell",.05)
    for s_ in(-1,1): box(.44,.86,.86,s_*.70,.14,.11,"white"); box(.50,.96,.12,s_*.70,.14,.95,"bluebell",.04); window(s_*.70,-.29,.28,.20,.50); window(s_*.32,-.47,.28,.16,.42); window(s_*.32,-.47,.92,.16,.46)
    box(.28,.06,.56,0,-.47,.11,"wood",.03); window(0,-.47,.92,.18,.46); cyl(.15,.06,0,-.545,1.80,"glass",.01,axis="y"); window(.92,.14,.30,.40,.46,side=True)
    for i,(c,w) in enumerate((("coral",.46),("honey",.40),("sage",.44),("bluebell",.36))): box(w,.32,.12,.68,-.60,.10+i*.12,c,.03,rz=.15*(i-1))
def slit(r): box(.33*r,2.06*r,1.03*r,0,-.03*r,.17*r,"navy",.03); rod((0,-.17*r,.47*r),(.2*r,-1.03*r,1.2*r),.13*r,"honey")
def lab_l():
    "A taller round house, a small dome beside it and a dish that listens."
    cyl(.95,.12,c="stone",b=.04); cyl(.60,1.18,-.20,.16,.11,"white",.03); cyl(.63,.07,-.20,.16,.68,"sand",.02); cyl(.66,.08,-.20,.16,1.27,"sand",.02); dome(.60,-.20,.16,1.33,"sky"); put(lambda: slit(.60),-.20,.16,1.27)
    cyl(.34,.56,.52,-.34,.11,"white",.03); cyl(.38,.07,.52,-.34,.66,"sand",.02); dome(.34,.52,-.34,.72,"sky"); box(.10,.70,.30,.52,-.35,.80,"navy",.02)
    box(.26,.06,.46,-.12,-.46,.11,"wood",.03)
    for x,z in((-.50,.34),(-.50,.88),(.10,.88),(-.20,.88)): a=math.asin((x+.20)/.62); box(.17,.05,.2,x,.16-.60*math.cos(a),z,"navy",.02,rz=a)
    cyl(.035,.42,-.66,-.48,.1,"white",.01); o=bowl([(0,.0),(.10,.02),(.19,.08),(.25,.17),(.23,.17),(.17,.10),(.09,.045),(0,.03)],-.66,-.48,.52,"white"); o.rotation_euler=(math.radians(52),0,math.radians(20)); ball(.045,-.62,-.64,.68,"honey")
def studio_l():
    "A second floor, a side room and two notes."
    box(1.12,1.08,1.52,-.30,.10,0,"plum"); box(1.22,1.18,.12,-.30,.10,1.50,"white",.04); box(.74,.86,.84,.58,.02,0,"plum"); box(.82,.94,.1,.58,.02,.82,"white",.04)
    cyl(.27,.05,-.42,-.45,1.02,"glass",.01,axis="y"); ring(.27,.045,-.42,-.47,1.02,"white"); window(.04,-.44,.86,.18,.34); box(.28,.06,.5,.0,-.44,0,"wood",.03); window(-.50,-.44,.18,.36,.30)
    cyl(.17,.05,.58,-.42,.44,"glass",.01,axis="y"); ring(.17,.035,.58,-.44,.44,"white"); window(.95,.02,.28,.40,.32,side=True); window(.26,.14,1.04,.36,.30,side=True)
    for x,z in((-.62,1.80),(-.14,1.86)): ball(.17,x,.08,z,"honey",(1.25,1,.9)); box(.07,.07,.66,x+.19,.08,z,"honey",.02)
    o=box(.55,.08,.16,-.19,.08,2.40,"honey",.03); o.rotation_euler[1]=-.125; ball(.15,.72,-.62,.14,"leaf"); ball(.11,.50,-.70,.1,"leaf")
def gym_l():
    "A hall upstairs, a long glass front and a heavier dumbbell."
    box(1.92,1.56,.12,c="stone",b=.03); box(1.72,1.22,.76,0,.10,.11,"coral"); box(1.82,1.32,.1,0,.10,.86,"white",.03); box(1.24,1.02,.66,-.22,.16,.95,"coral"); box(1.34,1.12,.1,-.22,.16,1.60,"white",.03)
    for x in(-.60,-.20): window(x,-.51,.2,.36,.48)
    box(.44,.06,.58,.28,-.51,.11,"white",.03); box(.17,.04,.48,.18,-.535,.13,"glass",.02); box(.17,.04,.48,.38,-.535,.13,"glass",.02); window(.68,-.51,.2,.24,.48); window(.86,.10,.28,.70,.40,side=True)
    window(-.22,-.35,1.10,.98,.32); window(.40,.16,1.12,.54,.32,side=True)
    rod((-.72,.16,1.96),(.28,.16,1.96),.052,"dark")
    for s_ in(-1,1): cyl(.25,.14,-.22+s_*.42,.16,1.96,"navy",.03,axis="x"); cyl(.19,.10,-.22+s_*.55,.16,1.96,"navy",.03,axis="x"); box(.07,.07,.28,-.22+s_*.22,.16,1.68,"dark",.01)
    for y in(-.24,.10,.44): pot(.66,y,"amber",.95,.95)
def lighthouse_l():
    "Half as tall again, with a house for the keeper."
    cyl(.95,.14,c="stone",b=.05); x,y=-.24,.14
    for i in range(6): cyl(.50-.045*i,.36,x,y,.13+.355*i,"white" if i%2 else "coral",.015,r2=.455-.045*i)
    cyl(.38,.08,x,y,2.26,"white",.02); cyl(.19,.30,x,y,2.33,"honey",.02); cyl(.31,.30,x,y,2.62,"coral",.02,r2=.02); ball(.05,x,y,2.93,"white"); box(.22,.06,.38,x,y-.485,.14,"navy",.03)
    for z in(.92,1.62): window(x,y-.42+(z-.9)*.09,z,.12,.18,"navy")
    box(.66,.58,.42,.50,-.30,.13,"white"); gable(.72,.82,.36,.50,-.30,.53,"coral",.04,along="x"); box(.17,.05,.29,.36,-.59,.13,"navy",.02); window(.62,-.59,.26,.16,.17); window(.83,-.30,.26,.2,.18,side=True); box(.12,.12,.26,.66,-.18,.72,"white",.02); ball(.11,-.44,-.62,.2,"leaf")
def hall_l():
    "Two wings, columns at the door and a dome on a ring of columns."
    box(1.92,1.56,.12,c="stone",b=.03); box(1.76,1.36,.10,y=.04,z=.11,c="white",b=.03); box(1.02,1.0,.86,0,.12,.2,"cream"); box(1.14,1.12,.1,0,.12,1.04,"sand",.03)
    for s_ in(-1,1):
        box(.40,.82,.66,s_*.66,.16,.2,"cream"); box(.46,.92,.1,s_*.67,.16,.84,"sand",.03); window(s_*.70,-.25,.32,.13,.38)
        for x in(.15,.40): cyl(.05,.62,s_*x,-.54,.2,"white",.012)
    window(.86,.16,.34,.40,.36,side=True); box(.24,.06,.48,0,-.38,.2,"wood",.03); box(1.0,.36,.09,0,-.48,.82,"white",.03); gable(1.0,.36,.24,0,-.48,.90,"white",.03)
    cyl(.50,.12,0,.14,1.13,"white",.02); cyl(.34,.36,0,.14,1.24,"cream",.01)
    for k in range(12): a=TAU*k/12; cyl(.034,.34,.42*math.cos(a),.14+.42*math.sin(a),1.24,"white",.006)
    cyl(.50,.09,0,.14,1.57,"white",.02); dome(.45,0,.14,1.65,"sage",1.08); cyl(.09,.14,0,.14,2.10,"white",.015); dome(.09,0,.14,2.24,"honey",1.1); cyl(.014,.36,0,.14,2.30,"white",.003); prism([(0,0),(.26,.075),(0,.15)],.03,.012,.14,2.50,"coral",.008)
def pennant(x, y, z, c="honey"): cyl(.014,.30,x,y,z,"white",.003); prism([(0,0),(.22,.065),(0,.13)],.026,x+.01,y,z+.16,c,.006)
def turret(x, y, h, r=.26, flag=None):
    cyl(r,h,x,y,0,"white",.03); cyl(r*1.34,r*1.9,x,y,h-.01,"coral",.03,r2=.02); window(x,y-r,h-.42,.11,.2,"navy")
    if flag: pennant(x,y,h+r*1.82,flag)
def castle_l():
    "Five towers, a high keep and flags."
    box(1.40,1.20,.80,0,.10,0,"cream")
    for i in range(5): box(.15,.14,.13,-.52+.26*i,-.43,.79,"cream",.02); box(.14,.15,.13,.63,-.36+.24*i,.79,"cream",.02)
    box(.66,.56,1.62,0,.22,0,"white",.04)
    for i in range(3): box(.15,.14,.13,-.25+.25*i,.01,1.61,"white",.02); box(.14,.15,.13,.26,.03+.19*i,1.61,"white",.02)
    turret(0,.36,2.02,.25,"honey"); turret(-.68,.62,1.42,.24); turret(.68,.62,1.42,.24); turret(-.70,-.46,1.10,.27,"honey"); turret(.70,-.46,1.10,.27,"honey")
    window(-.16,-.06,1.12,.12,.26); window(.16,-.06,1.12,.12,.26); box(.50,.14,.66,0,-.53,0,"white",.04); prism(arch(.32,.50),.06,0,-.605,0,"wood",.02)
    for i in range(3): box(.12,.14,.10,-.18+.18*i,-.53,.65,"white",.02)
def wheel_l():
    "Lights all the way round, twelve cabins and a little station under it."
    z=1.62; R=1.0; box(1.90,1.40,.1,c="stone",b=.03); box(.92,.62,.36,0,0,.09,"cream",.04); box(1.04,.74,.08,0,0,.44,"white",.03); box(.24,.05,.28,-.2,-.31,.1,"wood",.02); window(.18,-.31,.18,.26,.16); window(.46,0,.18,.26,.16,side=True)
    for y in(-.24,.24):
        ring(R,.05,0,y,z,"coral"); ring(.62,.026,0,y,z,"white"); prism(starline(.30,.5),.05,0,y,z,"honey",.015)
        for i in range(12): a=TAU*i/12; rod((0,y,z),(R*math.cos(a),y,z+R*math.sin(a)),.02,"white"); ball(.042,R*math.cos(a+TAU/24),y-.05,z+R*math.sin(a+TAU/24),"honey")
        for s_ in(-1,1): rod((0,y*1.5,z),(s_*.76,y*1.9,.08),.055,"cream")
    cyl(.14,.92,0,0,z,"honey",.03,axis="y")
    for i in range(12): a=TAU*i/12; box(.22,.28,.2,R*math.cos(a),0,z+R*math.sin(a)-.19,["sky","honey","sage","rose"][i%4],.06)
def bag(r, x, y, z, colors, n=12, long=1.55):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=32,radius=r,location=(x,y,z)); o=bpy.context.object
    for v in o.data.vertices:
        if v.co.z<0: k=1+(long-1)*(-v.co.z/r)**2; v.co.z*=k; f=1-.35*(-v.co.z/(r*long)); v.co.x*=f; v.co.y*=f
    finish(o,colors[0],0); [o.data.materials.append(mat(c)) for c in colors[1:]]
    for p in o.data.polygons: p.material_index=int((math.atan2(p.center.y,p.center.x)+math.pi)/TAU*n)%len(colors)
    return o
def balloon_l():
    "A much bigger one with a golden belt, and two small ones that came along."
    r,z=.92,1.86; bag(r,0,0,z,("coral","white"),12,1.5); o=ring(r*.985,.05,0,0,z-.05,"honey",axis="z")
    for k in range(16): a=TAU*k/16; ball(.085,.955*math.cos(a)*r/.92*.965,.955*math.sin(a)*r/.92*.965,z-.13,"honey",(1,1,1.1))
    box(.44,.44,.32,z=0,c="wood",b=.06); ring(.23,.035,0,0,.32,"honey",axis="z").scale=(1.05,1.05,1)
    for x in(-.18,.18):
        for y in(-.18,.18): rod((x,y,.26),(x*.95,y*.95,.68),.018,"dark")
    for x,y,h,c in((-.70,-.36,.86,"honey"),(.72,-.30,1.02,"sky")): bag(.25,x,y,h,(c,"white"),8,1.45); box(.10,.10,.08,x,y,h-.44,"wood",.02)
def cafe_l():
    "A second floor, a terrace beside it and a bigger cup."
    box(1.90,1.62,.1,c="stone",b=.03); box(1.62,1.10,.78,-.02,.20,.09,"butter",.08); box(1.74,1.22,.12,-.02,.20,.85,"white",.04); box(1.02,.94,.66,-.30,.24,.96,"butter",.07); box(1.14,1.06,.12,-.30,.24,1.60,"white",.04)
    box(.27,.06,.54,-.58,-.35,.09,"wood",.03); window(.16,-.35,.27,.86,.38); awning(1.08,.16,-.35,.70,"sage",.30,7); window(.79,.20,.3,.52,.34,side=True); window(-.54,-.23,1.10,.26,.34); window(-.08,-.23,1.10,.26,.34); window(.21,.24,1.10,.34,.34,side=True)
    bigcup(-.30,.22,1.715,1.36); parasol(.56,.10,.74,"coral",.96); parasol(.60,-.55,.80,"coral"); pot(-.16,-.62,"coral",.9,.09)
def greenhouse_l():
    "A palm house: a glass dome in the middle and a wing to each side."
    box(1.94,1.70,.1,c="stone",b=.03)
    def wing():
        box(.86,1.84,.2,z=.09,c="white",b=.03); box(.74,1.72,.03,z=.28,c=indoors("soil"),b=.01); plants([(.12,y,.46+.05*(k%2),.19+.03*(k%2),("leaf","sage")[k%2]) for k,y in enumerate((-.80,-.58,.58,.80))]+[(-.2,-.66,.42,.13,"leaf"),(-.2,.7,.42,.14,"leaf"),(.27,.72,.56,.06,"coral"),(.27,-.68,.54,.06,"honey"),(.20,.60,.68,.05,"rose")])
        see(prism(arch(.80,.66,.40),1.80,0,0,.29,"glass",0)); ribs(.80,.66,-.90,.90,8,.29,.26,.022)
    put(wing,0,.12,0,1,RIGHT); cyl(.66,.26,0,.02,.09,"white",.03); cyl(.60,.03,0,.02,.34,indoors("soil"),.01)
    plants([(-.28,-.20,.58,.23,"leaf"),(.26,-.24,.54,.20,"sage"),(.0,-.34,.50,.15,"leaf"),(.32,.2,.62,.24,"leaf"),(-.3,.2,.66,.26,"sage"),(-.30,-.40,.66,.06,"coral"),(.30,-.42,.62,.06,"rose"),(.06,-.48,.56,.055,"honey")])
    cyl(.05,.90,0,.05,.36,indoors("wood"),.01)
    for k in range(7): a=TAU*k/7+.3; tube([(0,.05,1.24),(.18*math.cos(a),.05+.18*math.sin(a),1.36),(.36*math.cos(a),.05+.36*math.sin(a),1.12)],.05,indoors("leaf"))
    prof=[(.60,0),(.60,.62)]+[(.60*math.cos(a),.62+.62*math.sin(a)) for a in [RIGHT*k/10 for k in range(1,10)]]+[(0,1.24)]; see(bowl(prof,0,.02,.35,"glass"))
    for k in range(12): a=TAU*k/12+.26; tube([(p*math.cos(a),.02+p*math.sin(a),.35+q) for p,q in prof[:-1]]+[(.06*math.cos(a),.02+.06*math.sin(a),1.585)],.024,"white")
    ring(.60,.034,0,.02,.97,"white",axis="z"); ring(.46,.022,0,.02,1.36,"white",axis="z"); cyl(.14,.12,0,.02,1.56,"white",.02); dome(.12,0,.02,1.67,"white",1.1); ball(.05,0,.02,1.84,"honey")
    box(.40,.12,.66,0,-.60,.09,"white",.04); box(.28,.05,.54,0,-.655,.11,"glass",.02); pot(.66,-.66,"coral",1.0,.09); pot(-.66,-.66,"amber",1.0,.09)
def hospital_l():
    "Five floors in the middle, three to each side."
    box(1.92,1.50,.1,c="stone",b=.03); box(1.76,.92,1.06,y=.16,z=.09,c="white",b=.05); box(1.84,1.0,.09,y=.16,z=1.13,c="mint",b=.03); box(.80,1.12,1.74,y=.08,z=.09,c="white",b=.05); box(.88,1.20,.1,y=.08,z=1.81,c="mint",b=.03)
    for s_ in(-1,1): storeys(s_*.64,-.30,.46,.24,3,2,.17,.30,ww=.14)
    storeys(.88,.16,.80,.24,3,3,.17,.30,ww=.14,side=True); storeys(0,-.48,.66,.80,3,3,.19,.32,ww=.14); storeys(.40,.08,.96,1.28,2,3,.17,.28,ww=.16,side=True)
    box(.46,.05,.44,0,-.485,.09,"glass",.03); box(.02,.03,.42,0,-.51,.10,"white",.005); box(.72,.36,.07,0,-.62,.60,"mint",.03)
    for x in(-.29,.29): cyl(.024,.52,x,-.75,.09,"white",.005)
    prism(heartline(.46),.24,0,-.06,1.92,"beat",.08); tree(-.70,-.56,.72); tree(.74,-.56,.62)
def courthouse_l():
    "Six columns, two wings and an upper hall that carries the scales."
    for i,(w,d) in enumerate(((1.94,1.74),(1.82,1.58),(1.70,1.42))): box(w,d,.09,y=.02,z=.085*i,c="stone" if i%2==0 else "white",b=.02)
    box(1.36,.90,.88,y=.18,z=.25,c="sand"); box(.30,.06,.60,y=-.28,z=.25,c="wood",b=.03)
    for x in(-.50,-.28,.28,.50): window(x,-.28,.46,.13,.38)
    for y in(.0,.36): window(.68,y,.46,.20,.38,side=True)
    for i in range(6): x=-.70+.28*i; cyl(.072,.88,x,-.48,.25,"white",.02); cyl(.095,.05,x,-.48,.25,"white",.012); cyl(.095,.05,x,-.48,1.08,"white",.012)
    box(1.68,1.32,.15,y=.04,z=1.12,c="white",b=.03); box(1.54,1.18,.11,y=.04,z=1.26,c="slate",b=.03); box(.86,.72,.40,y=.06,z=1.36,c="sand",b=.03); box(.98,.84,.09,y=.06,z=1.74,c="white",b=.03); box(.86,.72,.09,y=.06,z=1.82,c="slate",b=.03)
    for x in(-.24,0,.24): window(x,-.30,1.46,.12,.2)
    for y in(-.10,.20): window(.43,y,1.46,.13,.2,side=True)
    box(.42,.38,.08,y=.04,z=1.90,c="white",b=.03); scales(0,.04,1.97,1.2)
def theater_l():
    "A higher front between two round towers, with lights on all of it."
    box(1.94,1.66,.1,c="stone",b=.03); box(1.30,1.04,1.28,y=.28,z=.09,c="blossom",b=.05); box(1.40,1.14,.1,y=.28,z=1.35,c="white",b=.03); box(.96,.62,.42,y=.42,z=1.43,c="blossom",b=.04); box(1.06,.72,.09,y=.42,z=1.84,c="white",b=.03)
    prism(arch(1.42,1.78,.71),.32,0,-.34,.09,"white",.05); prism(arch(1.06,1.36,.53),.04,0,-.505,.17,"navy",.01); curtains(1.04,1.24,0,-.53,.24); bulbs(1.23,1.62,0,-.52,.13,15); box(1.16,.30,.16,0,-.64,.09,"wood",.03); box(.60,.14,.08,0,-.80,.09,"wood",.02)
    prism(starline(.19),.07,0,-.60,.54,"honey",.015); prism(starline(.31),.11,0,-.34,2.10,"honey",.02)
    for s_ in(-1,1): cyl(.20,1.44,s_*.76,-.32,.09,"blossom",.03); cyl(.235,.08,s_*.76,-.32,1.50,"white",.02); dome(.20,s_*.76,-.32,1.57,"coral",1.15); ball(.05,s_*.76,-.32,1.84,"honey"); [window(s_*.76,-.52,z,.11,.24) for z in(.42,.98)]
    window(.65,.36,.42,.52,.40,side=True)
def stadium_l():
    "Two rings of seats, a roof over the back and two tall lights."
    cyl(.98,.08,c="stone",b=.03).scale=(1,.94,1)
    bowl([(.82,.05),(.95,.62),(.92,.67),(.87,.67),(.87,.56)],c="white",sy=.94,lean=.40); bowl([(.885,.63),(.80,.54),(.80,.50),(.735,.46),(.735,.42)],c="coral",sy=.94,lean=.40); bowl([(.745,.43),(.745,.35),(.72,.33)],c="white",sy=.94,lean=.40); bowl([(.73,.34),(.66,.28),(.66,.24),(.60,.19),(.60,.06)],c="coral",sy=.94,lean=.40)
    cyl(.61,.05,z=.05,c="turf",b=0).scale=(1,.94,1); box(.02,1.02,.006,z=.10,c="white",b=0); ring(.16,.011,0,0,.102,"white",axis="z")
    # the roof, an open ring over the back half
    m=bpy.data.meshes.new("r"); n=40; v=[]
    for i in range(n+1):
        a=math.radians(-14)+math.radians(208)*i/n; up=.30*max(0,math.sin(a))
        for r_,h in((.99,1.00),(.68,1.08),(.68,1.12),(.99,1.05)): v.append((r_*math.cos(a),r_*.94*math.sin(a),h+up-.10))
    m.from_pydata(v,[],[(i*4+j,(i+1)*4+j,(i+1)*4+(j+1)%4,i*4+(j+1)%4) for i in range(n) for j in range(4)]+[(0,1,2,3),(n*4+3,n*4+2,n*4+1,n*4)]); q=bmesh.new(); q.from_mesh(m); bmesh.ops.recalc_face_normals(q,faces=q.faces); q.to_mesh(m); q.free()
    o=bpy.data.objects.new("r",m); bpy.context.collection.objects.link(o); finish(o,"white",.012)
    for k in range(9): a=math.radians(-8+196*k/8); up=.30*max(0,math.sin(a)); rod((.93*math.cos(a),.93*.94*math.sin(a),.5+.22*max(0,math.sin(a))),(.93*math.cos(a),.93*.94*math.sin(a),.94+up),.020,"steel")
    for x,y,t in((-.80,.56,.5),(.80,.56,-.5)): mast(x,y,1.95,1.3,t)
    for i in range(-4,5): a=-RIGHT+i*.27; box(.13,.05,.22,.865*math.cos(a),.865*.94*math.sin(a),.12,"glass",.02,a+RIGHT)
def workshop_l():
    "A longer hall, an office with a flat roof and two chimneys."
    box(1.94,1.60,.1,c="stone",b=.03); cyl(.13,2.14,-.44,.56,.1,"brick",.02,r2=.10); cyl(.13,.09,-.44,.56,2.08,"white",.02); cyl(.115,1.80,-.06,.58,.1,"brick",.02,r2=.09); cyl(.12,.08,-.06,.58,1.74,"white",.02)
    box(1.24,1.16,.92,.30,.08,.09,"brick",.04); box(1.28,1.20,.06,.30,.08,.97,"white",.02); sawteeth(1.24,1.16,3,.30,.08,1.0,.46); box(.62,1.26,1.32,-.62,.04,.09,"brick",.04); box(.70,1.34,.10,-.62,.04,1.39,"white",.03)
    box(.24,.05,.46,-.62,-.59,.09,"wood",.02); window(-.62,-.59,.72,.38,.20); window(-.62,-.59,1.04,.38,.20)
    box(.56,.06,.56,.06,-.51,.09,"white",.03)
    for k in range(5): box(.48,.03,.082,.06,-.545,.11+.105*k,"steel",.012)
    gearwheel(.27,.62,-.55,.54); gearwheel(.16,.40,-.55,.84,"white" if False else "steel"); window(.92,.08,.32,.70,.36,side=True)
    for x,y,z,r in((-.42,.56,2.30,.11),(-.30,.58,2.48,.16),(-.10,.58,2.62,.10),(-.05,.58,1.95,.09)): ball(r,x,y,z,"snow")
    box(.26,.26,.22,-.62,-.10,1.48,"steel",.03); ball(.12,.80,-.62,.2,"leaf")
GRAND=dict(tower=(tower_l,5.0),shop=(shop_l,3.6),cabin=(cabin_l,3.6),library=(library_l,3.6),lab=(lab_l,3.6),studio=(studio_l,4.2),gym=(gym_l,3.8),lighthouse=(lighthouse_l,4.6),hall=(hall_l,4.4),castle=(castle_l,4.4),wheel=(wheel_l,4.4),balloon=(balloon_l,4.6),
    cafe=(cafe_l,4.8),greenhouse=(greenhouse_l,3.6),hospital=(hospital_l,4.4),courthouse=(courthouse_l,4.4),theater=(theater_l,4.0),stadium=(stadium_l,3.6),workshop=(workshop_l,4.4))

# ---- the other colors: the same shapes with other clay, two for each building. Doors, coins, cups and hearts stay as they are.
DYES=dict(tower=(dict(sky="fern"),dict(sky="blossom")), shop=(dict(coral="slate",cream="whoney"),dict(coral="moss",cream="wrose")), cabin=(dict(wood="slate",coral="amber"),dict(wood="moss")),
    library=(dict(bluebell="moss",white="cream"),dict(bluebell="blossom",white="wrose")), lab=(dict(sky="sage",white="wsage"),dict(sky="mauve",white="wplum")), studio=(dict(plum="slate"),dict(plum="moss")),
    gym=(dict(coral="slate"),dict(coral="apricot")), lighthouse=(dict(coral="slate"),dict(coral="moss")), hall=(dict(sage="slate",cream="wblue"),dict(sage="mauve",cream="wrose")), castle=(dict(coral="slate"),dict(coral="mauve",cream="wplum")),
    wheel=(dict(coral="slate"),dict(coral="amber")), balloon=(dict(coral="slate"),dict(coral="amber")),
    branch=(dict(coral="moss",sand="wsage",steel="wsage"),dict(coral="mauve",sand="wplum",steel="wplum")), schoolhouse=(dict(coral="slate",cream="wblue"),dict(coral="apricot",cream="whoney")),
    cafe=(dict(butter="haze",sage="slate"),dict(butter="wsage",sage="amber")), greenhouse=(dict(white="sage"),dict(white="slate")), hospital=(dict(mint="slate"),dict(mint="blossom",white="wrose")),
    courthouse=(dict(slate="moss",sand="wsage"),dict(slate="mauve",sand="wplum")), theater=(dict(blossom="slate"),dict(blossom="fern")), stadium=(dict(coral="slate"),dict(coral="amber")),
    workshop=(dict(brick="haze",slate="blossom"),dict(brick="butter",slate="moss")))
for a,b in(("bank","branch"),("hq","branch"),("school","schoolhouse"),("campus","schoolhouse")): DYES[a]=DYES[b]
def dyed(f, dye):
    def g(): TINT.update(dye); f()
    return g
def more_town():
    "What make-town.py gets: the new ones, the grand ones and the colors."
    PIECES.update(MORE); FAIRY.update(beat=(1,.22,.30)) # the heart is lit at night
    for k,both in DYES.items():
        for n,dye in zip("bc",both): PIECES[f"{k}-{n}"]=dyed(PIECES[k],dye); SPAN.update({f"{k}-{n}":s for s in [dict(hq=5.4,campus=4.2).get(k)] if s})
    for k,(f,span) in GRAND.items(): PIECES[k+"-l"]=f; SPAN[k+"-l"]=span
