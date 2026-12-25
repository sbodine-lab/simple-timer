"""Puts every world together the way Sources/Town.swift does, to judge it as a picture.
  python3 Art/world-sheet.py [world ...]      writes build/world-<name>-day.png and -night.png, and with no names both sheets."""
import math, os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(HERE); T=os.path.join(HERE,"town"); W,H,K=460,372,2
src=open(os.path.join(ROOT,"Sources/World.swift")).read()
def table(name): return {k:[int(h,16) for h in v.split(",")] for k,v in re.findall(r"case \.(\w+): \[((?:0x\w+(?:, )?)+)\]",src[src.index(f"var {name}: [Int]"):].split("\n    }\n")[0])}
DAY,NIGHT=table("day"),table("night")
swift=open(os.path.join(ROOT,"Sources/TownArt.swift")).read()
drives=re.compile(r"(car|taxi|rover|loco|wagon)\d$"); lists={k:re.findall(r'"([\w-]+)"',re.search(r"let %s: Set = \[(.*?)\]"%k,swift).group(1)) for k in("small","large")}
def span(n):
    if drives.match(n): return 1.2
    if n.startswith("ground"): return 7.8
    if n.startswith("palm"): return 2.6
    if n.startswith("oak") or n in lists["small"]: return 1.9
    if n.startswith(("villa","aerostat")) or n in lists["large"]: return 3.6
    return dict(hq=5.4,campus=4.2,sleigh=4.6).get(n,3.1)
def middle(n): return .15 if drives.match(n) else 1.25 if n.startswith("aerostat") else .82
def rgb(h): return np.array([h>>16&255,h>>8&255,h&255],float)
def flat(x,y,z=0): return (.866*x+.5*y)*40,(-.227*x+.393*y+.891*z)*40
class Town:
    def __init__(s,world,dark,blocks=1):
        s.w,s.dark=world,dark; s.white=world in("lights","sweets","christmas"); s.blocks=[(0,0),(1,0),(1,1),(0,1)][:blocks] if blocks!=2 else [(0,0),(1,0)]
        m=max(b[0] for b in s.blocks)+1; n=max(b[1] for b in s.blocks)+1; s.x0,s.y0,s.x1,s.y1=-2.7,-2.7,-2.7+5.4*m,-2.7+5.4*n
        rw,rh=s.x1-s.x0+2.6,s.y1-s.y0+2.6; s.k=min(W/((.866*rw+.5*rh+.5)*40),(H-50)/((.227*rw+.393*rh+2.6)*40),1.05); s.mid=flat((s.x0+s.x1)/2,(s.y0+s.y1)/2,.5)
        g=(NIGHT if dark else DAY)[world]; t=np.linspace(1,0,H*K)[:,None]; at=[0,.6,.76,1]; cols=np.stack([np.interp(t[:,0],at,[rgb(c)[i] for c in g]) for i in range(3)],1)
        s.im=Image.fromarray(np.repeat(cols[:,None,:],W*K,1).round().astype(np.uint8)).convert("RGBA"); s.things=[]
    def px(s,p): return ((p[0]-s.mid[0])*s.k+W/2)*K,(H-((p[1]-s.mid[1])*s.k+H*.43))*K
    def file(s,n):
        q=("~" if s.white or s.dark else "")+("s" if s.white else "")+("n" if s.dark else "")
        for f in(n+q,n+("~n" if s.dark else ""),n):
            p=f"{T}/{f}.png"
            if os.path.exists(p): return Image.open(p).convert("RGBA")
        print("missing",n)
    def stand(s,n,x,y,z=0,scale=1,order=None,now=False,shade=0,alpha=1):
        i=s.file(n)
        if i is None: return
        if shade: s.shadow(x,y,shade*scale,z)
        side=span(n)*40*scale*s.k*K; a=.5-middle(n)*.891/span(n); X,Y=s.px(flat(x,y,z)); i=i.resize((round(side),)*2,Image.LANCZOS)
        if alpha<1: i.putalpha(i.getchannel("A").point(lambda v:int(v*alpha)))
        s.things.append((order if order is not None else -y*10+x*.01,i,round(X-side/2),round(Y-side*(1-a))))
        if now: s.flush()
    def flush(s):
        for _,i,x,y in sorted(s.things,key=lambda t:t[0]): l=Image.new("RGBA",s.im.size); l.paste(i,(x,y)); s.im=Image.alpha_composite(s.im,l)
        s.things=[]
    def blob(s,x,y,z,half,color,stops,flatly=True,wh=None,alpha=1):
        X,Y=s.px(flat(x,y,z)); yy,xx=np.mgrid[0:H*K,0:W*K]; u=(xx-X)/(40*s.k*K); v=-(yy-Y)/(40*s.k*K)
        if flatly: d=.866*.393+.5*.227; r=np.hypot((.393*u-.5*v)/d,(.227*u+.866*v)/d)/half
        else: r=np.hypot(u/(wh[0]/2),v/(wh[1]/2))
        a=np.interp(r,[0,.5,1],stops)*alpha; l=np.zeros((H*K,W*K,4),np.uint8); l[...,:3]=color; l[...,3]=(a*255).astype(np.uint8); s.im=Image.alpha_composite(s.im,Image.fromarray(l))
    def shadow(s,x,y,half,z=0): s.blob(x+.06,y-.06,z,half,(26,36,76),[.42,.34,0],alpha=.8 if s.dark else .55)
    def glow(s,x,y,z,w,h,a,c=(255,204,115)): s.blob(x,y,z,1,c,[.75,.28,0],False,(w,h),a)
    def slab(s,out,rnd,a,b,c,alpha=1):
        l=Image.new("RGBA",s.im.size); d=ImageDraw.Draw(l); x0,y0,x1,y1=s.x0-out,s.y0-out,s.x1+out,s.y1+out
        P=[(cx+rnd*math.cos(t),cy+rnd*math.sin(t)) for cx,cy,q in((x1-rnd,y1-rnd,0),(x0+rnd,y1-rnd,1),(x0+rnd,y0+rnd,2),(x1-rnd,y0+rnd,3)) for t in[(q+i/20)*math.pi/2 for i in range(21)]]
        for i in range(9 if b>a else 1): d.polygon([s.px(flat(x,y,a+(b-a)*i/8 if b>a else b)) for x,y in P],fill=tuple(int(v) for v in c)+(int(255*alpha),))
        s.im=Image.alpha_composite(s.im,l)
    def land(s,ground,trees,rim=None,seed=11,sand=None):
        import random; rng=random.Random(seed); q=s.file(ground); w=7.8*40; ax,ay=flat(-1.04,-1.04,-.82); g=np.array(q.getpixel((int(q.width*(.5+ax/w)),int(q.height*(.5-ay/w))))[:3],float)
        sd=sand if sand is not None else np.array((102,115,158) if s.white and s.dark else (107,107,138) if s.dark else (242,237,227) if s.white else (250,232,194),float)
        if s.w=="moon": sd=g*.80
        if s.w in EDGE: sd=np.array(EDGE[s.w][s.dark],float)
        s.slab(1.95,2.4,-.5,-.5,(255,255,255),.0 if s.w in("moon","clouds") else .12 if s.dark else .45); s.slab(1.55,2.1,-.5,-.5,(255,255,255),.0 if s.w in("moon","clouds") else .16 if s.dark else .6)
        s.slab(1.25,1.9,-.5,-.24,sd*.86); s.slab(1.25,1.9,-.24,-.24,sd); s.slab(.72,1.4,-.26,-.12,g*.88); s.slab(.72,1.4,-.12,-.12,g)
        if s.w=="clouds": # it lies in the clouds: some behind, more in front
            x0,y0,x1,y1=s.x0,s.y0,s.x1,s.y1
            for x,y,z,k in((x0-.6,y1+1.5,-.9,1.1),((x0+x1)/2-.6,y1+1.9,-.9,1.25),(x1-.2,y1+1.7,-.9,1.15)): s.stand("billow",x,y,z,k,order=-1000,now=True)
        for i,j in s.blocks: s.stand(ground,i*5.4,j*5.4,order=-j)
        s.flush()
        for i,j in s.blocks:
            for dx,dy in((-2.2,-2.2),(2.2,2.2),(2.2,-2.2)):
                s.stand("lamp",i*5.4+dx,j*5.4+dy,-.05,.9)
                if s.dark: s.glow(i*5.4+dx,j*5.4+dy,0,2.6,1.3,.55)
        def tree(x,y): s.stand(trees[int(rng.random()**1.4*len(trees))],x,y,-.1,rng.uniform(.8,1.15),shade=.42)
        x=s.x0+.2
        while x<=s.x1-.2:
            if rng.random()<.75: tree(x+rng.uniform(-.25,.25),s.y1+.4)
            if rng.random()<.3: tree(x+rng.uniform(-.25,.25),s.y0-.4)
            x+=1.15
        y=s.y0+.4
        while y<=s.y1-.4:
            if abs(y-(s.y0+s.y1)/2)>=1.3:
                if rng.random()<.7: tree(s.x0-.4,y)
                if rng.random()<.35: tree(s.x1+.4,y)
            y+=1.2
    def buildings(s,names):
        for k,n in enumerate(names):
            i,j=s.blocks[k//4]; px,py=[(-1,-1),(1,-1),(-1,1),(1,1)][k%4]; s.stand(n,i*5.4+px*1.04,j*5.4+py*1.04,shade=1.25)
EDGE=dict(clouds=((232,240,252),(112,124,172)),mushroom=((176,142,112),(84,76,98)),sweets=((240,196,140),(128,100,132))) # the rim of the island, where sand is wrong
# Where things look good: (picture, x from the left or right edge or the middle, y, height, size, shadow). The water is at -0.5.
HOUSES=dict(lights=["cabin","home-b","school","cottage"],sweets=["home","shop","library","castle"],puddles=["home-h","studio","bank","cottage-b"],bloom=["cottage","library","home-b","hall"],clouds=["home","lab","castle","school"],beach=["shop","cottage-b","home","gym"],camp=["cabin","home-h","library","shop"],
  moon=["home","lab","tower","studio"],orchard=["home","schoolhouse","cabin","shop"],mushroom=["cottage-h","home","library","cabin"],railway=["home-b","bank","hall","shop"],christmas=["home","shop","school","cabin"])
def dress(s):
    L,R,MY,F,B,MX=s.x0,s.x1,(s.y0+s.y1)/2,s.y0,s.y1,(s.x0+s.x1)/2; far=min(1.35,max(1,.9/s.k)); S=s.stand; n=s.dark; w=s.w; sea=-.5
    mark=lambda name,k=1,sh=.8: S(name,L-.42,MY,-.1,far*k,shade=sh)
    side=lambda name,y=0,k=1,sh=.42,x=0: S(name,R+.40+x,MY+y,-.1,k,shade=sh)
    if w=="lights": mark("igloo",.95,1.0); side("penguin",0,1); S("iceberg",MX-.2,F-3.2,sea,.9)
    if w=="sweets": mark("gingerbread",.95,1.0); side("donut",0,.95,.5); side("gumdrop",-1.5,1)
    if w=="puddles": S("bigduck",L+.9,F-3.0,sea,1.0); S("umbrella",L-.42,MY,-.1,1.05,shade=.7); S("paperboat",MX+2.4,F-2.5,sea,.9)
    if w=="bloom": mark("cherry",1.0,1.0); side("tulips",-.8,1.1); side("tulips",.5,1); S("swan",MX-.6,F-2.9,sea,1.0)
    if w=="clouds":
        for x,y,k in((L-2.1,MY+.6,.85),(L-1.9,F-.1,1.0),(L-.1,F-2.0,1.05),(MX+1.7,F-2.0,.9),(R+1.3,F-1.0,1.0),(R+2.1,MY-.3,.85),(R+2.0,B-.2,.7)): S("billow",x,y,-1.05,k,order=300-y)
        S("aerostat",L-.9,MY+.6,1.1,1.0,order=50); S("aerostat-b",MX+1.3,B+2.4,2.3,.62,order=-90); S("aerostat-c",R+1.5,MY+1.2,2.0,.7,order=40); S("kite",MX-1.2,B+1.0,2.7,.8,order=60)
    if w=="beach": mark("sandcastle",.95,1.0); side("parasol",0,1.0,.8); S("surfboards",L-.3,F+.5,-.1,.95,shade=.5)
    if w=="camp":
        mark("campfire",.95,1.0); side("tent",.4,1.0,.8); side("tent-b",-1.2,.85,.7); S("canoe",MX-.4,F-2.8,sea,1.0)
        if n: s.glow(L-.42,MY,.2,3.6,2.2,.7,(255,150,70))
    if w=="moon": mark("dome",1.0,1.1); side("dish",.2,1.0,.7); side("crater",-1.6,.7,0); S("rover0",MX+.4,F+.2,-.1); S("earth",-6.4,5.2,-.35,.95,order=-900)
    if w=="orchard": mark("scarecrow",1.05,.5); side("crates",0,.9,.6); side("hay",-1.6,.8,.7); S("tractor",MX-.2,F-.42,-.1,.8,shade=.7)
    if w=="mushroom":
        mark("bigshroom",1.0,.9); side("stump",0,.9,.6); side("hedgehog",-1.3,.9,.4)
    if w=="railway":
        mark("station",.85,1.2)
        for i,p in enumerate(("loco0","wagon0","wagon0")): S(p,MX+1.2-i*.86,F+.2,-.1,1.0,shade=.32)
    if w=="christmas": mark("bigtree"); side("snowman",0,.95)
def trees(w):
    t=re.search(r"case \.%s: \[(.*?)\]"%w,src[src.index("var trees"):]).group(1); return re.findall(r'"([\w-]+)"',t)
def ground(w): return "ground-"+w if w in("sweets","beach","moon","orchard","mushroom") or w=="railway" and os.path.exists(T+"/ground-railway.png") else "ground"
def make(w,dark,blocks=1):
    s=Town(w,dark,blocks); s.land(ground(w),trees(w)); s.buildings((HOUSES[w]*4)[:4*len(s.blocks)]); dress(s); s.flush(); return s.im.convert("RGB")
if __name__=="__main__":
    names=sys.argv[1:]; blocks=1
    if names and names[0].isdigit(): blocks=int(names.pop(0))
    os.makedirs(f"{ROOT}/build",exist_ok=True); all_=not names; names=names or list(DAY)
    for part,dark in(("day",False),("night",True)):
        ims=[make(w,dark,blocks) for w in names]
        for w,i in zip(names,ims): i.save(f"{ROOT}/build/world-{w}-{part}.png")
        if all_:
            S=Image.new("RGB",(4*W+50,3*H+40),"white")
            for k,i in enumerate(ims): S.paste(i.resize((W,H),Image.LANCZOS),(10+k%4*(W+10),10+k//4*(H+10)))
            S.save(f"{ROOT}/build/sheet-worlds-{part}.png")
