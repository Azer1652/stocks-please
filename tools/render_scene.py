"""Models and renders the desk in Blender (Cycles), then crushes it to 640x360 limited-palette pixel art.

usage: python tools/render_scene.py [state ...] [--draft]      (needs: pip install bpy pillow numpy)
States: morning market dusk night raid dark   (add --chair for the low, from-the-chair view used by title and endings)
The camera is orthographic, so every front-facing rectangle (CRT glass, window, paper slots) stays an
axis-aligned rectangle on screen. Their pixel rects are written to data/anchors.json for the game.
"""
import json, math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ART = os.path.join(ROOT, "assets", "art")
args = [a for a in sys.argv[1:] if not a.startswith("--")]
DRAFT = "--draft" in sys.argv
W, H, PPU = 640, 360, 50.0
PITCH = math.radians(45)
DESK_BACK_PX = 122  # screen y of the desk's back edge

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
C = sc.collection
MATS = {}


# ------------------------------------------------------------------ helpers
def mat(name, col=(.5, .5, .5), rough=.6, metal=0., emit=None, strength=1., noise=0., nscale=8., bump=0., spec=.4, glass=False):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); MATS[name] = m
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Specular IOR Level"].default_value = spec
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    if noise > 0 or bump > 0:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = nscale; n.inputs["Detail"].default_value = 6
        nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
        if noise > 0:
            mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"
            mx.inputs["A"].default_value = (*[c * (1 - noise) for c in col], 1)
            mx.inputs["B"].default_value = (*[min(1, c * (1 + noise)) for c in col], 1)
            nt.links.new(n.outputs["Fac"], mx.inputs["Factor"]); nt.links.new(mx.outputs["Result"], b.inputs["Base Color"])
        if bump > 0:
            bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump
            nt.links.new(n.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def wood(name, a, b_, scale=1.6, rough=.42):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); MATS[name] = m; m.use_nodes = True; nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value = rough
    tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (.35, 3.2, 1)
    wv = nt.nodes.new("ShaderNodeTexNoise"); wv.inputs["Scale"].default_value = scale * 2.2; wv.inputs["Detail"].default_value = 9; wv.inputs["Distortion"].default_value = .9
    rp = nt.nodes.new("ShaderNodeValToRGB"); rp.color_ramp.elements[0].position = .33; rp.color_ramp.elements[1].position = .68
    rp.color_ramp.elements[0].color = (*a, 1); rp.color_ramp.elements[1].color = (*b_, 1)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"]); nt.links.new(mp.outputs["Vector"], wv.inputs["Vector"])
    nt.links.new(wv.outputs["Fac"], rp.inputs["Fac"]); nt.links.new(rp.outputs["Color"], b.inputs["Base Color"])
    bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = .12
    nt.links.new(wv.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def cube(loc, size, m, bevel=.04, rot=(0, 0, 0), seg=3, name="cube"):
    me = bpy.data.meshes.new(name); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); C.objects.link(o); o.location = loc; o.rotation_euler = rot
    if bevel > 0:
        md = o.modifiers.new("b", "BEVEL"); md.width = bevel; md.segments = seg
    me.materials.append(m)
    for p_ in me.polygons: p_.use_smooth = False
    return o


def cyl(loc, r, h, m, rot=(0, 0, 0), r2=None, v=40, bevel=0., name="cyl", smooth=True, caps=True):
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, segments=v, radius1=r, radius2=r if r2 is None else r2, depth=h)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); C.objects.link(o); o.location = loc; o.rotation_euler = rot; me.materials.append(m)
    if bevel > 0: md = o.modifiers.new("b", "BEVEL"); md.width = bevel; md.segments = 3; md.limit_method = "ANGLE"
    if smooth:
        for p_ in me.polygons: p_.use_smooth = len(p_.vertices) == 4
    return o


def sphere(loc, r, m, scale=(1, 1, 1)):
    me = bpy.data.meshes.new("s"); bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=r); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("s", me); C.objects.link(o); o.location = loc; o.scale = scale; me.materials.append(m)
    for p_ in me.polygons: p_.use_smooth = True
    return o


def tube(pts, r, m):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 4
    sp = cu.splines.new("NURBS"); sp.points.add(len(pts) - 1); sp.use_endpoint_u = True; sp.order_u = 3
    for a, b in zip(sp.points, pts): a.co = (*b, 1)
    o = bpy.data.objects.new("t", cu); C.objects.link(o); cu.materials.append(m); return o


def parent(objs, loc, rot=(0, 0, 0)):
    e = bpy.data.objects.new("e", None); C.objects.link(e)
    for o in objs: o.parent = e
    e.location = loc; e.rotation_euler = rot
    return e


def light(kind, loc, energy, col, size=1., rot=(0, 0, 0), size_y=None, spot=None, blend=.5):
    l = bpy.data.lights.new("l", kind); l.energy = energy; l.color = col
    if kind == "AREA":
        l.size = size
        if size_y: l.shape = "RECTANGLE"; l.size_y = size_y
    elif kind in ("POINT", "SPOT"): l.shadow_soft_size = size
    if kind == "SPOT": l.spot_size = spot; l.spot_blend = blend
    o = bpy.data.objects.new("l", l); C.objects.link(o); o.location = loc; o.rotation_euler = rot
    return o


def aim(o, target):
    o.rotation_euler = (Vector(target) - o.location).to_track_quat("-Z", "Y").to_euler()


def dx(px): return (px - W / 2) / PPU                         # screen x -> world x
def dy(py, z=0.): return -(py - DESK_BACK_PX) / (PPU * math.sin(PITCH)) - z * math.cos(PITCH) / math.sin(PITCH)  # screen y -> desk y at height z


# ------------------------------------------------------------------ camera
cam_d = bpy.data.cameras.new("cam"); cam_d.type = "ORTHO"; cam_d.ortho_scale = W / PPU
cam = bpy.data.objects.new("cam", cam_d); C.objects.link(cam); sc.camera = cam
cam.rotation_euler = (math.pi / 2 - PITCH, 0, 0)
fwd = Vector((0, math.cos(PITCH), -math.sin(PITCH)))
center = Vector((0, dy(H / 2), 0))
cam.location = center - fwd * 30
cam_d.clip_end = 100

# ------------------------------------------------------------------ materials
desk_m = wood("desk", (.055, .024, .012), (.155, .072, .034))
beige = mat("beige", (.50, .45, .34), .55, noise=.12, nscale=3)
beige_d = mat("beige_d", (.33, .29, .215), .6, noise=.1, nscale=4)
black = mat("black", (.022, .022, .026), .45)
rubber = mat("rubber", (.035, .035, .04), .85)
brass = mat("brass", (.72, .46, .14), .28, metal=1.)
steel = mat("steel", (.45, .47, .5), .35, metal=1.)
green_leather = mat("leather", (.018, .062, .045), .72, noise=.25, nscale=30, bump=.25)
leather_edge = mat("ledge", (.09, .035, .02), .6, noise=.2, nscale=20)
wall_m = mat("wall", (.085, .105, .11), .95, noise=.22, nscale=1.2)
trim = mat("trim", (.12, .10, .085), .7, noise=.2, nscale=3)
paper = mat("paper", (.78, .72, .58), .95, noise=.05, nscale=5)
white = mat("white", (.75, .73, .68), .6)
red = mat("red", (.45, .035, .025), .5)

# ------------------------------------------------------------------ room
WIN = (228, 0, 432, 96)  # the glass, in screen pixels
desk = cube((0, -4, -.15), (16, 8.0, .3), desk_m, .06, name="desk")
zc = PPU * math.cos(PITCH)


def wz(py): return (DESK_BACK_PX - py) / zc   # screen y -> height on the wall (at y=0)


def wallbox(x0, y0, x1, y1, m, depth=.1, y=.12, bevel=.0):
    a, b = wz(y1), wz(y0)
    return cube(((dx(x0) + dx(x1)) / 2, y, (a + b) / 2), ((x1 - x0) / PPU, depth, b - a), m, bevel)


wallbox(-60, -80, WIN[0] - 6, 170, wall_m, .1, .1)
wallbox(WIN[2] + 6, -80, 700, 170, wall_m, .1, .1)
wallbox(WIN[0] - 7, WIN[3] + 5, WIN[2] + 7, 170, wall_m, .1, .1)
for o in range(-60, 700, 1): pass
fr = trim
wallbox(WIN[0] - 9, -40, WIN[0], WIN[3] + 8, fr, .24, .02, .02)
wallbox(WIN[2], -40, WIN[2] + 9, WIN[3] + 8, fr, .24, .02, .02)
wallbox(WIN[0] - 14, WIN[3], WIN[2] + 14, WIN[3] + 9, fr, .5, -.05, .03)
mid = (WIN[0] + WIN[2]) // 2
wallbox(mid - 2, -40, mid + 2, WIN[3], fr, .12, .02, .01)
wallbox(WIN[0], 40, WIN[2], 43, fr, .12, .02, .01)
wallbox(-60, 108, 700, 122, trim, .06, .03, .02)  # skirting behind the desk
# the glass is a holdout: the game draws the live city and rain behind it
hold = bpy.data.materials.new("hold"); hold.use_nodes = True
hold.node_tree.nodes.clear()
ho = hold.node_tree.nodes.new("ShaderNodeHoldout"); mo = hold.node_tree.nodes.new("ShaderNodeOutputMaterial")
hold.node_tree.links.new(ho.outputs[0], mo.inputs[0])
g = wallbox(WIN[0], -40, WIN[2], WIN[3], hold, .01, .16); g.visible_shadow = False; g.visible_diffuse = False; g.visible_glossy = False

# blotter
bx0, by0, bx1, by1 = 78, 190, 556, 350
cube(((dx(bx0) + dx(bx1)) / 2, (dy(by0) + dy(by1)) / 2, .012), ((bx1 - bx0) / PPU, dy(by0) - dy(by1), .03), green_leather, .02, name="blotter")
for x in (bx0 + 7, bx1 - 7):
    cube((dx(x), (dy(by0) + dy(by1)) / 2, .022), (.34, dy(by0) - dy(by1) + .04, .045), leather_edge, .02)

# ------------------------------------------------------------------ CRT + PC
ANCH = {}
SCREEN = (22, 22, 202, 150)
tilt = math.radians(14)
sw, sh = (SCREEN[2] - SCREEN[0]) / PPU, (SCREEN[3] - SCREEN[1]) / PPU / math.cos(PITCH - tilt)
crt = []
crt.append(cube((0, .95, .05), (sw + .62, 1.7, sh + .66), beige, .14, seg=4))
crt.append(cube((0, 2.0, .1), (sw - .3, 1.4, sh - .3), beige_d, .3, seg=4))
crt.append(cube((0, .09, .1), (sw + .34, .1, sh + .3), beige_d, .1))
glass_m = mat("crtglass", (.012, .03, .022), .08, spec=.7, emit=(.12, .9, .45), strength=.05)
crt.append(cube((0, .04, .1), (sw + .06, .06, sh + .06), black, .08))
scr = cube((0, .0, .1), (sw, .02, sh), glass_m, .0, name="screen"); crt.append(scr)
for i in range(4): crt.append(cube((sw / 2 - .15 - i * .22, .07, -sh / 2 - .13), (.13, .08, .05), beige_d, .015))
led_g = mat("ledg", (.05, .4, .1), .4, emit=(.1, 1, .25), strength=6)
crt.append(cube((-sw / 2 + .1, .07, -sh / 2 - .13), (.09, .06, .04), led_g, .01))
cx, cyp = (SCREEN[0] + SCREEN[2]) / 2, (SCREEN[1] + SCREEN[3]) / 2
PCY = 204  # bottom edge of the PC front on screen
pc_front = dy(PCY)
pc_h = .78
zc_scr = 0
# find monitor pivot so the glass lands exactly on SCREEN
z_guess = 2.35
e = parent(crt, (dx(cx), dy(cyp, z_guess), z_guess), (-tilt, 0, 0))
off = Vector((0, 0, .1)); off.rotate(e.rotation_euler); e.location -= off
pc = cube((dx(cx), pc_front + 1.35, pc_h / 2), (4.3, 2.7, pc_h), beige, .07)
slot = cube((dx(cx) - .35, pc_front - .005, pc_h * .56), (2.9, .06, .13), black, .02, name="slot")
cube((dx(cx) - .35, pc_front - .03, pc_h * .56 + .1), (3.1, .1, .05), beige_d, .015)
cube((dx(cx) - .35, pc_front - .03, pc_h * .56 - .1), (3.1, .1, .05), beige_d, .015)
cube((dx(cx) + 1.72, pc_front - .02, pc_h * .56), (.36, .06, .2), beige_d, .03)
cube((dx(cx) + 1.72, pc_front - .05, pc_h * .56), (.09, .04, .06), led_g, .01)
for i in range(9): cube((dx(cx) - 1.95 + i * .11, pc_front - .005, pc_h * .16), (.05, .04, .12), black, 0)

# ------------------------------------------------------------------ fax machine
fx, fy = dx(500), dy(176)
cube((fx, fy + .62, .26), (2.5, 1.25, .52), beige, .09)
cube((fx - .1, fy + .82, .62), (1.95, .72, .26), beige_d, .1, rot=(math.radians(-14), 0, 0))
cube((fx - .1, fy + .52, .72), (1.65, .06, .05), black, .01, name="faxslot")
cube((fx + .98, fy + .2, .56), (.36, .5, .05), black, .015)
for i in range(3):
    for j in range(4): cube((fx + .88 + i * .1, fy + .06 + j * .1, .59), (.065, .065, .03), white, .01)
cube((fx - .1, fy + .22, .545), (1.55, .44, .02), black, .02)
cube((fx - 1.05, fy + .3, .56), (.28, .9, .16), black, .06)  # handset
cube((fx - 1.05, fy + .66, .6), (.34, .24, .24), black, .06); cube((fx - 1.05, fy - .06, .6), (.34, .24, .24), black, .06)
cube((fx + .55, fy + .02, .3), (.3, .05, .08), mat("lcd", (.2, .3, .15), .4, emit=(.35, .6, .2), strength=1.2), .01)

# ------------------------------------------------------------------ banker's lamp
lx, ly = dx(398), dy(150)
cyl((lx, ly, .06), .36, .12, brass, bevel=.03); cyl((lx, ly, .14), .22, .06, brass, bevel=.02)
cyl((lx, ly, .75), .035, 1.25, brass)
sh_m = mat("shade", (.008, .17, .07), .46, emit=(.02, .75, .25), strength=.12, spec=.35)
sh_o = sphere((lx, ly, 1.22), 1.0, sh_m)
bm = bmesh.new(); bm.from_mesh(sh_o.data)
for v in bm.verts:  # squash the sphere towards a half-cylinder with soft ends
    v.co.x = math.copysign(abs(v.co.x) ** .45, v.co.x)
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -.05), plane_no=(0, 0, 1), clear_inner=True)
bm.to_mesh(sh_o.data); bm.free()
sh_o.scale = (.86, .40, .46)
cyl((lx, ly, 1.70), .07, .1, brass, bevel=.02); sphere((lx, ly, 1.78), .055, brass)
tube([(lx + .3, ly - .1, 1.2), (lx + .3, ly - .12, .85)], .01, brass)
bulb_m = mat("bulb", (1, .9, .7), .5, emit=(1, .72, .38), strength=18)
bulb = cyl((lx, ly, 1.2), .07, .9, bulb_m, rot=(0, math.pi / 2, 0))

# ------------------------------------------------------------------ police scanner (the heat gauge)
rx, ry = dx(272), dy(158)
cube((rx, ry + .3, .22), (1.35, .6, .44), black, .05)
cube((rx, ry - .005, .27), (1.16, .03, .2), mat("scanface", (.05, .05, .055), .5), .02, name="scanface")
for i in range(6): cube((rx - .5 + i * .08, ry - .01, .08), (.035, .03, .08), rubber, 0)
cyl((rx + .42, ry - .03, .09), .05, .06, steel, rot=(math.pi / 2, 0, 0))
tube([(rx + .55, ry + .45, .4), (rx + .6, ry + .47, 1.0), (rx + .72, ry + .5, 1.5)], .014, steel)

# ------------------------------------------------------------------ shredder
sx, sy = dx(603), dy(270)
cube((sx, sy + .55, .42), (1.32, 1.0, .84), mat("bin", (.06, .065, .075), .6), .07)
cube((sx, sy + .55, .92), (1.4, 1.08, .22), black, .07)
cube((sx, sy + .55, 1.035), (1.1, .15, .02), mat("mouth", (.002, .002, .002), .9), .0, name="shredslot")
cube((sx, sy + .36, 1.035), (1.12, .06, .025), steel, .01); cube((sx, sy + .74, 1.035), (1.12, .06, .025), steel, .01)
cube((sx + .5, sy + .12, 1.035), (.12, .1, .03), mat("redbtn", (.5, .02, .02), .4, emit=(1, .05, .03), strength=2.5), .01)
rng = np.random.default_rng(4)
for i in range(16):
    a = rng.uniform(-.55, .55); r0 = rng.uniform(-.9, .9)
    cube((sx + a, sy - .02 - rng.uniform(0, .2), .02 + i * .004), (.05, rng.uniform(.25, .5), .006), paper, 0, rot=(0, 0, r0))

# ------------------------------------------------------------------ file tray
tx, ty = dx(600), dy(345)
tr = wood("traywood", (.10, .045, .02), (.21, .10, .045), 2.2)
cube((tx, ty + .6, .04), (1.5, 1.24, .06), tr, .02)
cube((tx - .73, ty + .6, .17), (.07, 1.24, .32), tr, .02); cube((tx + .73, ty + .6, .17), (.07, 1.24, .32), tr, .02)
cube((tx, ty + 1.2, .17), (1.5, .07, .32), tr, .02); cube((tx, ty, .11), (1.5, .07, .2), tr, .02)

# ------------------------------------------------------------------ tool roll
ox, oy = dx(38), dy(350)
cube((ox, oy + 1.95, .015), (1.24, 3.95, .03), mat("roll", (.10, .042, .022), .8, noise=.3, nscale=14, bump=.3), .02)
for k in range(4): cube((ox, oy + .52 + k * .98, .035), (1.2, .06, .03), leather_edge, .01)

# ------------------------------------------------------------------ clutter
mx, my = dx(598), dy(166)
cyl((mx, my, .24), .21, .48, white, bevel=.02); cyl((mx, my, .475), .175, .02, mat("coffee", (.03, .012, .005), .15))
tube([(mx + .19, my, .38), (mx + .4, my, .36), (mx + .4, my, .14), (mx + .19, my, .1)], .032, white)
ax, ay = dx(340), dy(166)
cyl((ax, ay, .05), .24, .1, mat("ash", (.12, .16, .18), .1, spec=.9), bevel=.03); cyl((ax, ay, .1), .17, .02, mat("ashes", (.09, .085, .08), 1.))
cyl((ax + .1, ay - .02, .13), .022, .3, white, rot=(0, math.radians(78), .5)); cyl((ax - .06, ay + .05, .13), .022, .2, mat("filter", (.55, .3, .1), .8), rot=(0, math.radians(82), 2.2))
# wall: clock and calendar backing; the hands and dates are drawn live
kx, kz = dx(474), wz(36)
kr = (math.pi / 4, 0, 0)
kd = .42  # hang it proud of the wall, tipped to face the camera
cyl((kx, -kd, kz - kd), .47, .12, brass, rot=kr, bevel=.03); cyl((kx, -kd - .03, kz - kd + .03), .40, .1, paper, rot=kr, name="clockface")
wallbox(516, 10, 566, 72, paper, .03, .02, .005); wallbox(516, 6, 566, 14, red, .06, .02, .01)
wallbox(584, 14, 626, 62, trim, .05, .02, .01); wallbox(588, 18, 622, 58, mat("photo", (.10, .10, .09), .4, noise=.7, nscale=6), .06, .02, .0)
# cables
tube([(dx(214), dy(180), .03), (dx(224), dy(168), .03), (dx(238), dy(150), .03), (dx(246), dy(140), .03)], .02, rubber)
tube([(dx(562), dy(168), .03), (dx(574), dy(150), .03), (dx(570), dy(132), .03), (dx(585), dy(124), .03)], .02, rubber)


# ------------------------------------------------------------------ anchors
def proj(v):
    c = world_to_camera_view(sc, cam, Vector(v)); return (c.x * W, (1 - c.y) * H)


def rect_of(o):
    sc.render.resolution_x, sc.render.resolution_y = W, H
    bpy.context.view_layer.update()
    pts = [proj(o.matrix_world @ Vector(c)) for c in o.bound_box]
    xs, ys = [q[0] for q in pts], [q[1] for q in pts]
    return [round(min(xs)), round(min(ys)), round(max(xs)), round(max(ys))]


bpy.context.view_layer.update()
sc.render.resolution_x, sc.render.resolution_y = W, H
ANCH["window"] = list(WIN)
for n in ("screen", "slot", "faxslot", "scanface", "shredslot", "clockface"): ANCH[n] = rect_of(bpy.data.objects[n])
ANCH["calendar"] = [516, 10, 566, 72]
json.dump(ANCH, open(os.path.join(ROOT, "data", "anchors.json"), "w"), indent=1)
print(ANCH)

# ------------------------------------------------------------------ lighting states
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
winc = Vector((dx(330), .5, wz(30)))
window = light("AREA", winc, 100, (.55, .72, 1), 4, size_y=2.4); aim(window, (0, -5, 0))
lamp = light("AREA", (lx, ly - .05, 1.1), 60, (1, .70, .38), 1.2, size_y=.3)
lamp2 = light("SPOT", (lx - .3, ly - .3, 5.2), 20, (1, .70, .40), .5, spot=math.radians(88), blend=.95); aim(lamp2, (dx(330), dy(262), 0))
crtl = light("AREA", (dx(cx), dy(PCY) - .9, 2.4), 8, (.25, 1, .55), 2.6); aim(crtl, (dx(cx), dy(300), 0))
key = light("AREA", (-3, -15, 9), 60, (.8, .85, 1), 6); aim(key, (0, -2, 0))
siren_r = light("AREA", winc + Vector((-1.4, .2, .3)), 0, (1, .03, .02), .8); aim(siren_r, (-2, -5, 0))
siren_b = light("AREA", winc + Vector((1.4, .2, .3)), 0, (.04, .12, 1), .8); aim(siren_b, (2.5, -5, 0))

STATES = {  # window energy/colour, lamp, crt, key, world, sirens
    "morning": dict(win=(420, (.50, .68, 1)), lamp=1.0, crt=26, key=(1500, (.62, .74, 1)), w=(.05, .06, .085)),
    "market": dict(win=(560, (.72, .80, 1)), lamp=.8, crt=28, key=(2100, (.80, .85, 1)), w=(.07, .075, .09)),
    "dusk": dict(win=(420, (1, .40, .20)), lamp=1.25, crt=26, key=(900, (1, .66, .58)), w=(.05, .035, .05)),
    "night": dict(win=(150, (.16, .26, .75)), lamp=.45, crt=28, key=(420, (.34, .44, 1)), w=(.016, .02, .05)),
    "raid": dict(win=(40, (.2, .3, .8)), lamp=0, crt=0, key=(130, (.35, .45, 1)), w=(.008, .009, .02), siren=1500),
    "dark": dict(win=(90, (.2, .32, .8)), lamp=0, crt=0, key=(120, (.35, .45, 1)), w=(.008, .010, .024)),
}

r = sc.render
r.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 24 if DRAFT else 64
sc.cycles.use_denoising = True; sc.cycles.max_bounces = 5
r.film_transparent = True; r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGBA"
SS = 1 if DRAFT else 2
r.resolution_x, r.resolution_y = W * SS, H * SS
sc.view_settings.view_transform = "AgX"
try: sc.view_settings.look = "AgX - Medium High Contrast"
except Exception as ex: print("look:", ex)


def pixelate(src, dst, colors=80, dither=.022):
    from PIL import Image
    im = Image.open(src).convert("RGBA").resize((W, H), Image.BOX)
    a = np.asarray(im).astype(np.float32) / 255
    rgb, al = a[..., :3], a[..., 3]
    rgb = np.where(al[..., None] > 0, rgb / np.maximum(al[..., None], 1e-3) if False else rgb, 0)
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .47
    t = np.tile(bay, (H // 4 + 1, W // 4 + 1))[:H, :W, None]
    q = np.clip(rgb + t * dither, 0, 1)
    base = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
    pal = base.quantize(colors, method=Image.MEDIANCUT, kmeans=3)
    out = Image.fromarray((q * 255).astype(np.uint8)).quantize(palette=pal, dither=Image.NONE).convert("RGB")
    out.putalpha(Image.fromarray(((al > .5) * 255).astype(np.uint8)))
    out.save(dst, optimize=True)


tmp = os.path.join(os.environ.get("TMPDIR", "/tmp"), f"scene_raw_{os.getpid()}.png")
CHAIR = "--chair" in sys.argv
if CHAIR:
    cam_d.type = "PERSP"; cam_d.lens = 27; cam.location = (.75, -9.6, 4.3); aim(cam, (-.35, -.6, 1.05))
    wallbox(WIN[0] - 9, -160, WIN[2] + 9, -40, wall_m, .1, .1); wallbox(-60, -160, WIN[0] - 6, -80, wall_m, .1, .1); wallbox(WIN[2] + 6, -160, 700, -80, wall_m, .1, .1)
    wallbox(-300, -160, -60, 170, wall_m, .1, .1); wallbox(700, -160, 900, 170, wall_m, .1, .1)
    STATES["title"] = dict(win=(300, (.22, .36, .95)), lamp=.7, crt=120, key=(260, (.34, .44, 1)), w=(.016, .02, .05))
    bpy.context.view_layer.update()
    ch = {n: rect_of(bpy.data.objects[n]) for n in ("screen",)}
    ch["window"] = [round(v) for v in (*proj((dx(WIN[0]), .1, wz(-40))), *proj((dx(WIN[2]), .1, wz(WIN[3]))))]
    json.dump(ch, open(os.path.join(ROOT, "data", "anchors_chair.json"), "w"), indent=1); print(ch)
    r.resolution_x, r.resolution_y = W * SS, H * SS
REGION = next((tuple(int(v) for v in a[9:].split(",")) for a in sys.argv if a.startswith("--region=")), None)
if REGION:
    r.use_border = True
    r.border_min_x, r.border_max_x = REGION[0] / W, REGION[2] / W
    r.border_min_y, r.border_max_y = 1 - REGION[3] / H, 1 - REGION[1] / H
for st in (args or STATES.keys()):
    s = STATES[st]
    window.data.energy, window.data.color = s["win"][0], s["win"][1]
    lamp.data.energy = 45 * s["lamp"]; lamp2.data.energy = 900 * s["lamp"]
    for mname, base in (("bulb", 18), ("shade", .16)):
        next(n for n in MATS[mname].node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Emission Strength"].default_value = base * s["lamp"]
    crtl.data.energy = s["crt"]
    key.data.energy, key.data.color = s["key"][0], s["key"][1]
    bg.inputs[0].default_value = (*s["w"], 1)
    siren_r.data.energy = siren_b.data.energy = s.get("siren", 0)
    r.filepath = tmp
    bpy.ops.render.render(write_still=True)
    dst = os.path.join(ART, f"{'chair' if CHAIR else 'desk'}_{st}.png")
    if REGION:  # touch up one part of an existing picture
        from PIL import Image
        old = Image.open(dst).convert("RGBA"); old.load()
        pixelate(tmp, dst); new = Image.open(dst).convert("RGBA").crop(REGION); new.load()
        old.paste(new, REGION[:2]); old.save(dst, optimize=True)
    else: pixelate(tmp, dst)
    print("rendered", st)
