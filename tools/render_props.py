"""Draggable desk props and the phone close-up, rendered straight down with transparent backgrounds."""
import math, sys
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from bl import *

P = 50.0  # pixels per unit


def stage(w, h):
    sc = reset(); world((.35, .38, .45), .55)
    camera((0, 0, 20), rot=(0, 0, 0), ortho=max(w, h) / P)
    light("AREA", (3, 4, 6), 420, (1, .82, .6), 2.5, (0, 0, 0)); light("AREA", (-5, 3, 5), 160, (.6, .75, 1), 4, (0, 0, 0))


only = sys.argv[1:]


def want(n): return not only or n in only


if want("torch"):  # UV lamp: 24x74, bulb end up
    stage(24, 74)
    b = mat("b", (.03, .03, .035), .4); y = mat("y", (.07, .07, .08), .35, metal=.6); v = mat("v", (.25, .1, .6), .2, emit=(.45, .15, 1), strength=5)
    cyl((0, -.25, 0), .13, .92, b, (math.pi / 2, 0, 0)); cyl((0, .36, 0), .13, .3, y, (-math.pi / 2, 0, 0), r2=.21); cyl((0, .58, 0), .215, .17, y, (math.pi / 2, 0, 0), bevel=.02)
    cyl((0, .675, 0), .18, .04, v, (math.pi / 2, 0, 0))
    for i in range(6): cyl((0, -.6 + i * .1, 0), .138, .03, y, (math.pi / 2, 0, 0))
    cube((0, .12, .13), (.09, .16, .05), mat("sw", (.5, .06, .05), .5), .02)
    render("prop_torch", 24, 74, colors=20, transparent=True)
if want("loupe"):  # 56x96; the glass is a hole, the game draws the magnified paper through it
    stage(56, 96)
    br = mat("br", (.75, .5, .17), .25, metal=1.); wd = mat("wd", (.16, .06, .03), .35, noise=.4, nscale=9, stretch=(1, .2, 1))
    torus((0, .42, 0), .48, .055, br); torus((0, .42, .03), .425, .02, mat("dk", (.1, .08, .05), .4, metal=1.))
    cyl((0, -.17, 0), .05, .2, br, (math.pi / 2, 0, 0)); cyl((0, -.56, 0), .095, .62, wd, (math.pi / 2, 0, 0), r2=.07, bevel=.02); cyl((0, -.89, 0), .08, .07, br, (math.pi / 2, 0, 0), bevel=.02)
    render("prop_loupe", 56, 96, colors=20, transparent=True)
if want("pen"):  # 14x78, nib up
    stage(14, 78)
    r_ = mat("r", (.55, .03, .025), .25); k = mat("k", (.03, .03, .03), .3)
    cyl((0, -.12, 0), .085, .95, r_, (math.pi / 2, 0, 0)); cyl((0, .46, 0), .085, .22, k, (-math.pi / 2, 0, 0), r2=.03); cyl((0, .62, 0), .028, .12, r_, (-math.pi / 2, 0, 0), r2=.012)
    cyl((0, -.64, 0), .088, .12, k, (math.pi / 2, 0, 0), bevel=.02); cube((.05, -.42, .07), (.035, .4, .03), mat("cl", (.7, .7, .72), .3, metal=1.), .01)
    render("prop_pen", 14, 78, colors=16, transparent=True)
if want("book"):  # rulebook, closed: 54x70
    stage(54, 70)
    c = mat("c", (.17, .035, .03), .55, noise=.25, nscale=12, bump=.25); g = mat("g", (.7, .5, .2), .3, metal=1.)
    cube((.03, -.02, -.06), (.96, 1.24, .1), mat("pg", (.75, .7, .55), .9), .02); cube((0, 0, .02), (1.0, 1.3, .06), c, .03); cube((-.46, 0, .035), (.1, 1.3, .07), mat("sp", (.1, .02, .02), .5), .02)
    for x in (.44, ):
        for y in (.59, -.59): cube((x, y, .045), (.13, .13, .05), g, .015)
    cube((.04, .28, .055), (.56, .26, .02), mat("lb", (.78, .72, .56), .9), .0)
    render("prop_book", 54, 70, colors=24, transparent=True)
if want("phone"):  # small burner on the desk: 26x58
    for big in (False, True):
        k = 1. if not big else 5.6
        w, h = (26, 58) if not big else (150, 330)
        stage(w, h)
        if big: light("AREA", (-9, 8, 18), 1700, (.55, .7, 1), 8, (0, 0, 0)); light("AREA", (12, 4, 14), 1000, (1, .75, .5), 6, (0, 0, 0))
        body = mat("body", (.045, .055, .085), .42, noise=.08, nscale=2); face = mat("face", (.10, .115, .15), .5); key_ = mat("key", (.42, .44, .46), .5)
        cube((0, -.02 * k, 0), (.48 * k, 1.06 * k, .16 * k), body, .1 * k, seg=6)
        cyl((-.15 * k, .5 * k, 0), .035 * k, .16 * k, body, (math.pi / 2, 0, 0))
        cube((0, .2 * k, .07 * k), (.39 * k, .36 * k, .05 * k), face, .03 * k)
        cube((0, .2 * k, .092 * k), (.33 * k, .29 * k, .012 * k), mat("lcd", (.24, .33, .12), .35, emit=(.45, .7, .15), strength=.35 if big else 1.4), .006 * k)
        cube((0, .43 * k, .08 * k), (.13 * k, .016 * k, .012 * k), mat("ear", (.01, .01, .01), .8), 0)
        cube((0, -.06 * k, .08 * k), (.14 * k, .05 * k, .03 * k), key_, .02 * k)
        for i in range(3):
            for j in range(4): cube(((i - 1) * .135 * k, (-.17 - j * .095) * k, .08 * k), (.105 * k, .06 * k, .03 * k), key_, .022 * k)
        if big: cube((-.16 * k, -.06 * k, .08 * k), (.1 * k, .045 * k, .03 * k), mat("grn", (.05, .32, .12), .5), .02 * k); cube((.16 * k, -.06 * k, .08 * k), (.1 * k, .045 * k, .03 * k), mat("rd", (.42, .05, .05), .5), .02 * k)
        render("phone_big" if big else "prop_phone", w, h, colors=40 if big else 18, transparent=True)
if want("key"):  # EXECUTE keycap: up and pressed, 132x44
    for dn in (False, True):
        stage(132, 44)
        base = mat("kb", (.02, .02, .022), .6); cap = mat("kc", (.55, .045, .03), .38)
        cube((0, 0, -.2), (2.62, .86, .1), base, .04)
        cube((0, -.02 if not dn else -.05, 0 if not dn else -.08), (2.44, .70, .3 if not dn else .16), cap, .1, seg=5); cube((0, .01 if not dn else -.03, .15 if not dn else .0), (2.2, .5, .04), mat("kt", (.66, .06, .04), .45), .05)
        render("key_down" if dn else "key_up", 132, 44, colors=20, transparent=True)
