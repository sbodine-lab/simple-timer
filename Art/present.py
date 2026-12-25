"""The present that opens, in three pictures that lie exactly on top of each other: what is behind the things inside,
what is in front of them, and the lid.  blender -b -P Art/present.py -- [gift-back gift-front gift-lid]
Clay, light and colors are those of make-icons.py."""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "make-icons.py")).read().split("\nnames=sys.argv")[0]
exec(compile(src, os.path.join(here, "make-icons.py"), "exec"))

S, T, H = .86, .05, .62          # how wide, how thick, how high
LID = .20
def unseen(o): o.visible_camera = False; return o
RIBBON = "honey"
def walls():
    "Nothing overlaps, or its edges would show through where the other half is left out."
    k, i = S/2 - T/2, S - 2*T - .004
    behind = [box(i, i, T, 0, 0, .004, "coral", .01), box(i, T, H-.012, 0, k-.004, .004, "coral", .02), box(T, S-T-.004, H-.012, -k+.004, T/2, .004, "coral", .02)]
    before = [box(S, T, H, 0, -k, 0, "coral", .03), box(T, S-T, H, k, T/2, 0, "coral", .03),
              box(.19, T+.03, H-.004, 0, -k-.006, 0, RIBBON, .014), box(T+.03, .19, H-.004, k+.006, 0, 0, RIBBON, .014)]
    return behind, before
def back():
    b, f = walls(); [unseen(o) for o in f]
def front_():
    b, f = walls(); [unseen(o) for o in b]
def lid():
    b, f = walls(); [unseen(o) for o in b + f]
    from mathutils import Matrix
    w = S + .10; low = H - .07
    box(w, w, LID, 0, 0, low, "coral", .045)
    box(.20, w + .024, LID + .012, 0, 0, low, RIBBON, .03); box(w + .024, .20, LID + .012, 0, 0, low, RIBBON, .03)
    top = low + LID; turn = Matrix.Rotation(math.radians(28), 4, "Z")
    for s_ in (-1, 1): # two soft loops that face you, leaning outwards
        o = ring(.150, .062, c=RIBBON)
        o.matrix_world = Matrix.Translation((0, 0, top + .035)) @ turn @ Matrix.Rotation(math.radians(s_*52), 4, "Y") @ Matrix.Translation((0, -.02, .175)) @ Matrix.Diagonal((.74, 1.0, 1.16, 1)) @ Matrix.Rotation(math.pi/2, 4, "X")
    o = ball(.098, 0, 0, 0, RIBBON); o.matrix_world = Matrix.Translation((0, 0, top + .055)) @ turn @ Matrix.Translation((0, -.05, 0)) @ Matrix.Diagonal((1.05, .95, .95, 1))
PARTS = {"gift-back": back, "gift-front": front_, "gift-lid": lid}

def shoot(name):
    bpy.ops.wm.read_factory_settings(use_empty=True); mats.clear()
    s = bpy.context.scene; s.render.engine = "CYCLES"
    p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "METAL"; p.get_devices()
    for d in p.devices: d.use = d.type == "METAL"
    s.cycles.device = "GPU"; s.cycles.samples = 64; s.cycles.use_denoising = True
    s.render.film_transparent = True; s.view_settings.view_transform = "Standard"
    s.render.resolution_x = s.render.resolution_y = 640; s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (1, .97, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .58
    def area(loc, size, power, col=(1, 1, 1)):
        l = bpy.data.lights.new("a", "AREA"); l.size = size; l.energy = power; l.color = col; o = bpy.data.objects.new("a", l); s.collection.objects.link(o); o.location = loc
        o.rotation_euler = (Vector((0, 0, .4)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    area((-3.5, -4, 6), 3, 285, (1, .96, .9)); area((5, -2, 3), 4, 90, (.9, .94, 1)); area((1, 5, 5), 3, 130); area((-1.5, -5, 4), 4, 120, (1, .97, .95))
    az, el = math.radians(28), math.radians(17)
    t = Vector((0, 0, .52)); d = Vector((math.sin(az)*math.cos(el), -math.cos(az)*math.cos(el), math.sin(el)))
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = 1.62; o = bpy.data.objects.new("c", c); s.collection.objects.link(o)
    o.location = t + d*12; o.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler(); s.camera = o
    PARTS[name]()
    s.render.filepath = os.path.join(here, "icons", name + ".png"); bpy.ops.render.render(write_still=True)
wanted = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
for n in wanted or PARTS: shoot(n)
