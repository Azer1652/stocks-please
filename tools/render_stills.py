"""Full-screen stills for the endings (640x360). usage: python tools/render_stills.py [beach cubicle sunrise box]"""
import math, sys, random
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from bl import *

only = sys.argv[1:]


def want(n): return not only or n in only


def grad(name, stops, z0, z1, strength=1.):
    """emissive vertical gradient (skies)"""
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission"); em.inputs[1].default_value = strength
    ge = nt.nodes.new("ShaderNodeNewGeometry"); sx = nt.nodes.new("ShaderNodeSeparateXYZ"); mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = z0; mr.inputs["From Max"].default_value = z1
    rp = nt.nodes.new("ShaderNodeValToRGB"); cr = rp.color_ramp
    while len(cr.elements) < len(stops): cr.elements.new(.5)
    for e, (p, c) in zip(cr.elements, stops): e.position = p; e.color = (*c, 1)
    nt.links.new(ge.outputs["Position"], sx.inputs[0]); nt.links.new(sx.outputs["Z"], mr.inputs["Value"]); nt.links.new(mr.outputs["Result"], rp.inputs["Fac"])
    nt.links.new(rp.outputs["Color"], em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs[0]); return m


def city(y, n, zmax, lit, seed, col=(.02, .025, .04), litcol=(1, .7, .35), x=60):
    rnd = random.Random(seed); b = mat(f"bld{seed}", col, .9); w = mat(f"lit{seed}", (0, 0, 0), .9, emit=litcol, strength=3)
    for i in range(n):
        cx = rnd.uniform(-x, x); wd = rnd.uniform(3, 8); h = rnd.uniform(.3, 1) ** 1.6 * zmax
        cube((cx, y, h / 2 - 4), (wd, 4, h + 8), b, 0)
        for k in range(int(lit * h)): cube((cx + rnd.uniform(-.42, .42) * wd, y - 2.05, rnd.uniform(0, h - .6)), (.35, .1, .45), w, 0)


if want("beach"):  # KINGPIN
    reset(); world((.35, .6, .95), .5)
    camera((0, -9, 1.7), (0.6, 10, 1.9), lens=30)
    sky = cube((0, 300, 60), (900, 1, 400), grad("sky", [(0, (1, .55, .25)), (.12, (1, .72, .42)), (.38, (.45, .72, .95)), (1, (.08, .32, .75))], 0, 150, 1.1), 0)
    sky.visible_shadow = False
    sun = sphere((34, 280, 24), 11, mat("sun", (1, 1, 1), emit=(1, .82, .5), strength=16)); sun.visible_shadow = False
    cube((0, 150, -.35), (900, 300, .1), mat("sea", (.01, .16, .22), .12, bump=.5, nscale=1.2, stretch=(.25, 1.6, 1), spec=.8), 0)
    for i, y in enumerate((-.4, .6, 2.4)): cube((0, y, -.28 + .006 * i), (900, .16 + .1 * i, .02), mat("foam", (.95, .95, .9), .9), 0, rot=(0, 0, .02 * (i - 1)))
    cube((0, -11, -.45), (200, 21, .3), mat("sand", (.78, .58, .34), .95, noise=.15, nscale=5, bump=.35), .1, rot=(-.02, 0, 0))
    bark = mat("bark", (.22, .13, .07), .9, bump=.6, nscale=7); leaf = mat("leaf", (.03, .16, .045), .5, noise=.5, nscale=3)
    tube([(-5.6, -1, -.4), (-5.3, -1, 2), (-4.4, -1.2, 4), (-3.2, -1.4, 5.3)], .16, bark)
    for k in range(9):
        a = k / 9 * math.tau; L = 2.7
        for t in range(16):
            f = t / 15; px, py, pz = -3.2 + math.cos(a) * L * f, -1.4 + math.sin(a) * L * f * .8, 5.35 + .7 * f - 1.9 * f * f
            wd = .55 * math.sin(math.pi * min(1, f * .9 + .12))
            cube((px, py, pz), (.12, wd * 1.5, .02), leaf, 0, rot=(0, .3 + f * 1.1, a))
    wd = mat("deck", (.42, .24, .12), .6, noise=.3, nscale=4); cv = mat("canvas", (.78, .12, .08), .9); cw = mat("canvas2", (.92, .88, .78), .9)
    for i in range(9): cube((1.5 + i * .13, -4.2, .42), (.125, 1.9, .04), cv if i % 2 else cw, 0, rot=(.35, 0, 0))
    for x in (1.38, 2.7): cube((x, -4.2, .36), (.07, 2.1, .07), wd, .01, rot=(.35, 0, 0)); cube((x, -4.5, .1), (.07, 1.7, .07), wd, .01, rot=(-.3, 0, 0))
    cyl((3.35, -4.8, .05), .3, .5, wd); cyl((3.35, -4.8, .46), .07, .26, mat("glass", (.95, .6, .15), .1, spec=.9), r2=.11)
    tube([(3.37, -4.8, .5), (3.42, -4.82, .72)], .012, cw)
    cube((.3, -5.2, -.12), (.62, .22, .4), mat("case", (.03, .03, .035), .35), .04, rot=(0, .1, .3)); cube((.3, -5.2, .12), (.2, .04, .06), mat("brs", (.7, .5, .2), .3, metal=1.), .02, rot=(0, .1, .3))
    light("SUN", (30, 40, 20), 4.5, (1, .78, .5), .03, (-10, -40, 0)); light("AREA", (-6, -14, 8), 700, (.7, .8, 1), 8, (0, 0, 0))
    render("end_beach", 640, 360, 96, colors=96)

if want("cubicle"):  # WHISTLEBLOWER
    reset(); world((.4, .44, .42), .22)
    camera((0, -6.2, 3.1), (0, 1, 1.35), lens=30)
    fab = mat("fab", (.24, .27, .25), .98, noise=.25, nscale=60); edge = mat("edge", (.12, .13, .13), .5); top = mat("top", (.46, .44, .38), .55); bg_ = mat("bge", (.45, .42, .33), .55)
    cube((0, 1.8, 1.6), (6.4, .12, 3.6), fab, .02); cube((-3.2, -.6, 1.6), (.12, 4.9, 3.6), fab, .02); cube((3.2, -.6, 1.6), (.12, 4.9, 3.6), fab, .02)
    cube((0, 1.8, 3.44), (6.5, .18, .1), edge, .02); cube((-3.2, -.6, 3.44), (.18, 4.9, .1), edge, .02); cube((3.2, -.6, 3.44), (.18, 4.9, .1), edge, .02)
    cube((0, .8, .9), (6.2, 1.9, .1), top, .03)
    cube((0, 1.2, 1.85), (1.7, 1.2, 1.4), bg_, .12); cube((0, .58, 1.9), (1.35, .04, 1.02), mat("scr", (.02, .03, .05), .2, emit=(.28, .36, .55), strength=.8), .05); cube((0, 1.1, 1.05), (.9, .8, .2), bg_, .05)
    for i in range(5): cube((-.1, .555, 2.2 - i * .14), (.9 - (i * 37 % 5) * .1, .01, .03), mat("tx", (0, 0, 0), emit=(.75, .85, 1), strength=2), 0)
    cube((0, .15, .99), (1.4, .5, .07), bg_, .03)
    for r_ in range(4):
        for c_ in range(13): cube((-.6 + c_ * .1, .32 - r_ * .11, 1.035), (.08, .09, .03), mat("ky", (.6, .57, .47), .6), .01)
    pw = mat("pw", (.8, .78, .7), .9, noise=.04)
    for i in range(14): cube((-2.1 + (i % 3) * .02, .8, .97 + i * .03), (.75, 1.0, .025), pw, 0, rot=(0, 0, (i * 29 % 7 - 3) * .025))
    for i in range(10): cube((2.1, .8, .97 + i * .03), (.75, 1.0, .025), pw, 0, rot=(0, 0, (i * 17 % 7 - 3) * .03))
    cyl((1.1, .5, 1.12), .11, .3, pw); cube((-1.25, 1.72, 2.5), (.7, .02, .9), mat("cal", (.75, .73, .66), .9), 0); cube((-1.25, 1.70, 2.86), (.7, .02, .16), mat("calr", (.35, .06, .05), .8), 0)
    cube((1.4, 1.72, 2.55), (.9, .02, .6), mat("kit", (.18, .28, .22), .7, noise=.6, nscale=3), 0)
    cube((0, -2.0, .75), (1.0, .2, 1.1), edge, .12); cube((0, -1.6, .35), (1.1, .9, .15), edge, .06)
    for x in (-3.5, 3.5):
        t_ = mat("tube", (1, 1, 1), emit=(.8, 1, .88), strength=7); cube((x * .5, .2, 5.6), (.5, 3.4, .06), t_, .01)
    light("AREA", (0, -.5, 5.4), 210, (.80, 1, .88), 3.5, (0, 0, 0))
    render("end_cubicle", 640, 360, 96, colors=72)

if want("sunrise"):  # CLEAN HANDS: the phone, in a glass of water
    reset(); world((.5, .45, .55), .25)
    camera((0, -5.2, 1.75), (0, 3, 1.75), lens=36)
    sky = cube((0, 190, 30), (500, 1, 160), grad("sky2", [(0, (1, .60, .28)), (.18, (1, .68, .42)), (.42, (.72, .62, .70)), (1, (.30, .42, .66))], -8, 62, 1.15), 0); sky.visible_shadow = False
    sn = sphere((-22, 180, 9), 7, mat("sn", (1, 1, 1), emit=(1, .8, .5), strength=14)); sn.visible_shadow = False
    city(150, 34, 38, .0, 3, (.42, .30, .32), x=120); city(100, 26, 24, .1, 5, (.20, .15, .19), x=80); city(62, 18, 12, .3, 8, (.075, .06, .09), x=50)
    fr = mat("fr", (.32, .28, .24), .6, noise=.15, nscale=3)
    for x in (-4.4, 0, 4.4): cube((x, 0, 2.6), (.2 if x else .12, .3, 6), fr, .02)
    cube((0, -.6, .1), (10, 1.6, .2), fr, .04); cube((0, 0, 3.05), (9, .16, .1), fr, .02); cube((0, 0, 5.4), (10, .3, .3), fr, .02)
    gl = mat("gl", (.93, .98, 1), .02, trans=1., spec=.6)
    cyl((1.25, -.85, .85), .5, 1.3, gl, bevel=.02); wt = mat("wt", (.70, .88, .95), .03, trans=1.); cyl((1.25, -.85, .72), .455, .95, wt)
    cube((1.28, -.86, .72), (.36, .15, .86), mat("ph", (.03, .035, .05), .5), .06, rot=(.05, .28, .15)); cube((1.24, -.96, .9), (.24, .03, .22), mat("ld", (.10, .13, .08), .4), .01, rot=(.05, .28, .15))
    cyl((-1.5, -.8, .42), .24, .46, mat("mug", (.7, .68, .62), .5), bevel=.03); torus((-1.76, -.8, .42), .13, .035, mat("mug"), (math.pi / 2, 0, 0)); cyl((-1.5, -.8, .63), .2, .02, mat("cof", (.05, .02, .01), .2))
    pp = mat("pp", (.72, .69, .62), .95, noise=.35, nscale=20, stretch=(1, 5, 1)); cube((-.35, -.95, .22), (1.1, .75, .05), pp, .01, rot=(0, 0, .2))
    light("SUN", (-20, 60, 14), 3.6, (1, .66, .38), .03, (6, -20, 0)); light("AREA", (0, -5, 5), 110, (.7, .75, 1), 5, (0, 0, 1))
    render("end_sunrise", 640, 360, 128, colors=96)

if want("box"):  # TERMINATED: a cardboard box on a wet pavement
    reset(); world((.10, .13, .18), .5)
    camera((0, -7.5, 2.1), (.3, 2, 1.0), lens=34)
    cube((0, 6, -.1), (60, 30, .2), mat("pave", (.045, .05, .055), .16, noise=.35, nscale=1.4, bump=.12, spec=.7), 0)
    for i in range(-9, 10): cube((i * 1.6, 1.4, .0), (.03, 9, .015), mat("gap", (.012, .013, .016), .5), 0)
    wl = mat("wl", (.09, .085, .085), .85, noise=.3, nscale=2); cube((0, 6, 4), (40, .4, 9), wl, 0)
    for x in (-3.0, 3.6): cube((x, 5.6, 2.3), (.35, .5, 4.6), mat("stone", (.16, .155, .15), .8, noise=.2), .04)
    cube((.3, 5.72, 1.9), (5.8, .1, 3.9), mat("dg", (.05, .07, .09), .1, emit=(1, .72, .4), strength=.55), 0)
    for x in (-2.6, -1.15, .3, 1.75, 3.2): cube((x, 5.62, 1.9), (.08, .12, 3.9), mat("dfr", (.02, .02, .022), .4), 0)
    cube((.3, 5.4, 4.15), (7.2, .7, .5), mat("sgn", (.02, .022, .025), .5), .03)
    kb = mat("kb", (.34, .20, .10), .9, noise=.12, nscale=6)
    cube((-1.0, -.6, .5), (1.7, 1.2, 1.0), kb, .02, rot=(0, 0, .25)); cube((-1.0, -.6, 1.0), (1.55, 1.05, .05), mat("in", (.05, .03, .015), .9), 0, rot=(0, 0, .25))
    cube((-1.75, -.85, 1.1), (.05, 1.1, .5), kb, 0, rot=(0, -.8, .25)); cube((-.2, -.36, 1.1), (.05, 1.1, .5), kb, 0, rot=(0, .8, .25))
    cyl((-1.35, -.55, 1.18), .05, .8, mat("lp", (.7, .5, .2), .3, metal=1.), rot=(.1, .25, 0)); sphere((-1.2, -.55, 1.62), 1, mat("lps", (.01, .22, .09), .15, spec=.8), (.42, .2, .2))
    cube((-.75, -.5, 1.2), (.5, .04, .62), mat("frm", (.12, .06, .03), .5), .01, rot=(.2, .1, .4)); cube((-.76, -.53, 1.2), (.4, .03, .5), mat("pic", (.4, .4, .38), .6, noise=.6, nscale=4), 0, rot=(.2, .1, .4))
    cyl((-1.0, -.85, 1.12), .13, .3, mat("mg", (.7, .68, .62), .5), rot=(.2, 0, 0))
    light("AREA", (.3, 5.0, 3.2), 520, (1, .68, .36), 4.5, (0, -4, 0)); light("SPOT", (-4.5, -3, 7), 900, (.65, .78, 1), .3, (-1, -.6, 0), spot=1.0, blend=.6)
    rn = mat("rn", (.4, .5, .6), .3, emit=(.6, .72, .9), strength=.35); rnd = random.Random(2)
    for i in range(420):
        y = rnd.uniform(-5, 5); o = cube((rnd.uniform(-7, 7), y, rnd.uniform(0, 6)), (.008, .008, rnd.uniform(.2, .5)), rn, 0, rot=(0, .06, 0)); o.visible_shadow = False
    render("end_box", 640, 360, 96, colors=72)
