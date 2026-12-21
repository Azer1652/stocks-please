"""Small Blender helpers shared by render_props.py and render_stills.py."""
import math, os
import bpy, bmesh
import numpy as np
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ART = os.path.join(ROOT, "assets", "art")
TMP = os.path.join(os.environ.get("TMPDIR", "/tmp"), f"raw_{os.getpid()}.png")
MATS = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
    sc = bpy.context.scene
    sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 6
    sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
    return sc


def world(col, strength=1.):
    bg = next(n for n in bpy.context.scene.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (*col, 1); bg.inputs[1].default_value = strength


def mat(name, col=(.5, .5, .5), rough=.6, metal=0., emit=None, strength=1., noise=0., nscale=8., bump=0., spec=.4, trans=0., alpha=1., stretch=(1, 1, 1)):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); MATS[name] = m; m.use_nodes = True; nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for k, v in (("Base Color", (*col, 1)), ("Roughness", rough), ("Metallic", metal), ("Specular IOR Level", spec), ("Transmission Weight", trans), ("Alpha", alpha)):
        b.inputs[k].default_value = v
    if emit: b.inputs["Emission Color"].default_value = (*emit, 1); b.inputs["Emission Strength"].default_value = strength
    if noise > 0 or bump > 0:
        tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
        n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = nscale; n.inputs["Detail"].default_value = 7
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"]); nt.links.new(mp.outputs["Vector"], n.inputs["Vector"])
        if noise > 0:
            mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"
            mx.inputs["A"].default_value = (*[c * (1 - noise) for c in col], 1); mx.inputs["B"].default_value = (*[min(1, c * (1 + noise)) for c in col], 1)
            nt.links.new(n.outputs["Fac"], mx.inputs["Factor"]); nt.links.new(mx.outputs["Result"], b.inputs["Base Color"])
        if bump > 0:
            bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump
            nt.links.new(n.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def _obj(bm, m, loc, rot, smooth=False):
    me = bpy.data.meshes.new("o"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("o", me); bpy.context.scene.collection.objects.link(o)
    o.location = loc; o.rotation_euler = rot; me.materials.append(m)
    if smooth:
        for p in me.polygons: p.use_smooth = len(p.vertices) <= 4
    return o


def cube(loc, size, m, bevel=.03, rot=(0, 0, 0), seg=3):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.)
    for v in bm.verts: v.co = Vector([v.co[i] * size[i] for i in range(3)])
    o = _obj(bm, m, loc, rot)
    if bevel: md = o.modifiers.new("b", "BEVEL"); md.width = bevel; md.segments = seg
    return o


def cyl(loc, r, h, m, rot=(0, 0, 0), r2=None, v=48, bevel=0., caps=True):
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=caps, segments=v, radius1=r, radius2=r if r2 is None else r2, depth=h)
    o = _obj(bm, m, loc, rot, True)
    if bevel: md = o.modifiers.new("b", "BEVEL"); md.width = bevel; md.segments = 3; md.limit_method = "ANGLE"
    return o


def sphere(loc, r, m, scale=(1, 1, 1)):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=r)
    o = _obj(bm, m, loc, (0, 0, 0), True); o.scale = scale; return o


def tube(pts, r, m, taper=None):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 5
    sp = cu.splines.new("NURBS"); sp.points.add(len(pts) - 1); sp.use_endpoint_u = True; sp.order_u = 3
    for a, b in zip(sp.points, pts): a.co = (*b, 1)
    o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o); cu.materials.append(m); return o


def torus(loc, R, r, m, rot=(0, 0, 0)):
    pts = [(R * math.cos(a / 32 * math.tau), R * math.sin(a / 32 * math.tau), 0) for a in range(33)]
    o = tube(pts, r, m); o.location = loc; o.rotation_euler = rot; return o


def light(kind, loc, energy, col=(1, 1, 1), size=1., target=None, size_y=None, spot=1., blend=.5):
    l = bpy.data.lights.new("l", kind); l.energy = energy; l.color = col
    if kind == "AREA":
        l.size = size
        if size_y: l.shape = "RECTANGLE"; l.size_y = size_y
    elif kind == "SUN": l.angle = size
    else: l.shadow_soft_size = size
    if kind == "SPOT": l.spot_size = spot; l.spot_blend = blend
    o = bpy.data.objects.new("l", l); bpy.context.scene.collection.objects.link(o); o.location = loc
    if target is not None: o.rotation_euler = (Vector(target) - o.location).to_track_quat("-Z", "Y").to_euler()
    return o


def camera(loc, target=None, rot=None, ortho=None, lens=35):
    d = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", d); sc = bpy.context.scene; sc.collection.objects.link(o); sc.camera = o
    o.location = loc; d.clip_end = 2000
    if target is not None: o.rotation_euler = (Vector(target) - o.location).to_track_quat("-Z", "Y").to_euler()
    if rot is not None: o.rotation_euler = rot
    if ortho: d.type = "ORTHO"; d.ortho_scale = ortho
    else: d.lens = lens
    return o


def render(name, w, h, samples=96, ss=2, colors=48, dither=.022, transparent=False, edge=.5):
    from PIL import Image
    sc = bpy.context.scene; r = sc.render
    r.film_transparent = transparent; r.resolution_x, r.resolution_y = w * ss, h * ss
    r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGBA"; r.filepath = TMP; sc.cycles.samples = samples
    bpy.ops.render.render(write_still=True)
    im = Image.open(TMP).convert("RGBA").resize((w, h), Image.BOX); a = np.asarray(im).astype(np.float32) / 255
    rgb, al = a[..., :3], a[..., 3]
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .47
    t = np.tile(bay, (h // 4 + 1, w // 4 + 1))[:h, :w, None]
    pal = Image.fromarray((rgb * 255).astype(np.uint8)).quantize(colors, method=Image.MEDIANCUT, kmeans=3)
    out = Image.fromarray((np.clip(rgb + t * dither, 0, 1) * 255).astype(np.uint8)).quantize(palette=pal, dither=Image.NONE).convert("RGB")
    if transparent: out.putalpha(Image.fromarray(((al > edge) * 255).astype(np.uint8)))
    out.save(os.path.join(ART, name + ".png"), optimize=True); os.remove(TMP); print("rendered", name)
