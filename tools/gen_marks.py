"""Company logos (plus their outdated versions), signature specimens (plus forgeries) and UV watermarks.

usage: python tools/gen_marks.py <dir with handwriting .ttf files>
Writes atlases to assets/art and per-officer cell indices to data/signatures.json.
"""
import glob, json, math, os, random, sys
from PIL import Image, ImageDraw, ImageFont, ImageChops

ROOT = os.path.join(os.path.dirname(__file__), "..")
FONTDIR = sys.argv[1]
ART = os.path.join(ROOT, "assets", "art")
COMP = json.load(open(os.path.join(ROOT, "data", "companies.json")))
S = 8  # supersample

# ---------------------------------------------------------------- logos (26x26, two-tone)
L = 26


def canvas(n=L):
    im = Image.new("L", (n * S, n * S), 0)
    return im, ImageDraw.Draw(im)


def p(*pts):
    return [(x * S, y * S) for x, y in pts]


def box(a, b, c, d):
    return [a * S, b * S, c * S, d * S]


def logo(cid, old=False):
    im, d = canvas()
    W = 255
    if cid == "HLXA":
        for i in range(0, 25, 1):
            a = i / 24 * math.pi * 2 + (math.pi / 2 if old else 0)
            for s in (0, math.pi):
                x = 13 + 8 * math.sin(a + s)
                d.ellipse(box(x - 1.6, i, x + 1.6, i + 3), fill=W)
            if i % 4 == 2:
                x = 8 * math.sin(a)
                d.rectangle(box(13 - abs(x), i + 1, 13 + abs(x), i + 2), fill=W)
    elif cid == "CRVD":
        d.polygon(p((2, 18), (10, 8), (17, 5), (24, 9), (18, 11), (16, 19), (8, 23)), fill=W)
        d.ellipse(box(17, 7, 19, 9), fill=0)
        if old: d.rectangle(box(0, 23, 26, 25), fill=W)
    elif cid == "OSMR":
        d.ellipse(box(2, 2, 24, 24), fill=W); d.ellipse(box(6, 6, 20, 20), fill=0)
        d.pieslice(box(7, 7, 19, 19), 90 if old else 270, 270 if old else 90, fill=W)
    elif cid == "BNWL":
        for x, y in ((5, 5), (9, 2), (17, 23), (21, 19)): d.ellipse(box(x - 4, y - 1, x + 4, y + 6) if y < 10 else box(x - 4, y - 5, x + 4, y + 2), fill=W)
        d.line(p((7, 7), (19, 19)), fill=W, width=6 * S)
        if old: d.line(p((19, 5), (6, 20)), fill=W, width=3 * S)
    elif cid == "MICRO":
        d.rectangle(box(6, 6, 20, 20), fill=W); d.rectangle(box(9, 9, 17, 17), fill=0)
        for i in range(4):
            o = 7 + i * 3.4
            d.rectangle(box(o, 2, o + 1.6, 24), fill=W) if not old else d.rectangle(box(2, o, 24, o + 1.6), fill=W)
        d.rectangle(box(9, 9, 17, 17), fill=0); d.rectangle(box(12, 12, 17, 17), fill=W)
    elif cid == "NMBS":
        d.ellipse(box(2, 9, 12, 19), fill=W); d.ellipse(box(7, 4, 19, 17), fill=W); d.ellipse(box(14, 9, 24, 19), fill=W)
        d.rectangle(box(7, 13, 19, 19), fill=W)
        for x in ((7, 12, 17) if not old else (12,)): d.line(p((x + 1, 20), (x - 1, 25)), fill=W, width=int(1.8 * S))
    elif cid == "QBYT":
        d.polygon(p((23, 1), (8, 12), (5, 20), (13, 17)) if not old else p((3, 1), (18, 12), (21, 20), (13, 17)), fill=W)
        d.line(p((3, 25), (20, 4)) if not old else p((23, 25), (6, 4)), fill=W, width=int(1.6 * S))
        d.rectangle(box(14, 21, 24, 23.5), fill=W)
    elif cid == "ZODI":
        for i in range(8):
            a = i * math.pi / 4
            r = 12 if (i % 2 == 0) != old else 7
            d.polygon(p((13 + r * math.cos(a), 13 + r * math.sin(a)), (13 + 4 * math.cos(a + .6), 13 + 4 * math.sin(a + .6)), (13 + 4 * math.cos(a - .6), 13 + 4 * math.sin(a - .6))), fill=W)
        d.ellipse(box(10, 10, 16, 16), fill=0)
    elif cid == "BLTH":
        d.polygon(p((1, 16), (25, 16), (21, 23), (5, 23)), fill=W)
        d.polygon(p((12, 2), (12, 14), (3, 14)) if not old else p((14, 2), (14, 14), (23, 14)), fill=W)
        d.rectangle(box(12.4, 1, 13.8, 16), fill=W)
        if not old: d.polygon(p((15, 6), (15, 14), (21, 14)), fill=W)
    elif cid == "GNTR":
        d.rectangle(box(2, 4, 24, 7), fill=W); d.rectangle(box(4, 4, 7, 24), fill=W); d.rectangle(box(19, 4, 22, 24), fill=W)
        d.rectangle(box(12, 7, 14, 12), fill=W); d.rectangle(box(9, 12, 17, 18) if not old else box(9, 17, 17, 23), fill=W)
        if old: d.rectangle(box(12, 7, 14, 17), fill=W)
    elif cid == "OSPR":
        d.polygon(p((1, 5), (13, 11), (25, 5), (20, 15), (13, 17), (6, 15)), fill=W)
        d.polygon(p((13, 14), (17, 24), (9, 24)), fill=W)
        if old: d.ellipse(box(10, 1, 16, 7), fill=W)
    elif cid == "SBLH":
        d.pieslice(box(2, 2, 24, 24), 180, 360, fill=W)
        for k in range(3): d.rectangle(box(2 + (k * 2 if not old else 0), 15 + k * 3.6, 24 - (k * 2 if not old else 0), 17 + k * 3.6), fill=W)
        d.rectangle(box(12, 5, 14, 13), fill=0)
    elif cid == "NPYR":
        d.polygon(p((13, 1), (21, 13), (20, 20), (13, 25), (6, 20), (5, 13), (10, 11)), fill=W)
        d.polygon(p((13, 12), (17, 19), (13, 23), (9, 19)), fill=0 if not old else W)
        if old: d.rectangle(box(0, 22, 26, 25), fill=W)
    elif cid == "BTRN":
        d.polygon(p((13, 1), (22, 24), (4, 24)), fill=W); d.polygon(p((13, 9), (17, 21), (9, 21)), fill=0)
        for y in ((12, 17) if not old else (20,)): d.rectangle(box(8, y, 18, y + 1.8), fill=W)
    elif cid == "SOLV":
        d.ellipse(box(7, 7, 19, 19), fill=W)
        for i in range(8 if not old else 4):
            a = i * 2 * math.pi / (8 if not old else 4)
            d.line(p((13 + 8 * math.cos(a), 13 + 8 * math.sin(a)), (13 + 12 * math.cos(a), 13 + 12 * math.sin(a))), fill=W, width=int(2.2 * S))
    elif cid == "DYNO":
        pts = p((15, 1), (5, 15), (12, 15), (9, 25), (21, 10), (14, 10))
        if old: pts = [(26 * S - x, y) for x, y in pts]
        d.polygon(pts, fill=W)
        d.arc(box(1, 1, 25, 25), 100, 200, fill=W, width=2 * S)
    elif cid == "GLDC":
        d.pieslice(box(2, 3, 24, 25), 180, 360, fill=W); d.rectangle(box(4, 13, 22, 22), fill=W)
        for x in ((8, 13, 18) if not old else (13,)): d.line(p((x - 1.5, 11), (x + 1.5, 7)), fill=0, width=int(1.7 * S))
        d.rectangle(box(6, 17, 20, 18.6), fill=0)
    elif cid == "MIRB":
        d.polygon(p((9, 1), (17, 1), (17, 6), (21, 12), (21, 25), (5, 25), (5, 12), (9, 6)), fill=W)
        d.rectangle(box(8, 14, 18, 21) if not old else box(5, 14, 21, 16), fill=0)
        if not old: d.ellipse(box(10.5, 15, 15.5, 20), fill=W)
    elif cid == "OSLT":
        d.ellipse(box(2, 7, 19, 19), fill=W); d.polygon(p((16, 13), (25, 6), (25, 20)), fill=W); d.ellipse(box(5, 10.5, 7.5, 13), fill=0)
        if old: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    elif cid == "POMD":
        d.ellipse(box(3, 7, 23, 25), fill=W); d.polygon(p((13, 8), (16, 1), (22, 2), (18, 7)) if not old else p((13, 8), (10, 1), (4, 2), (8, 7)), fill=W)
        d.pieslice(box(7, 11, 19, 22), 90, 200, fill=0)
    elif cid == "STRV":
        d.polygon(p((13, 1), (25, 9), (1, 9)), fill=W)
        for x in ((4, 11.5, 19) if not old else (4, 9, 14, 19)): d.rectangle(box(x, 11, x + 3, 20), fill=W)
        d.rectangle(box(1, 22, 25, 25), fill=W)
    elif cid == "HALC":
        d.arc(box(2, 2, 24, 24), 0, 360, fill=W, width=int(2.4 * S))
        d.polygon(p((5, 16), (12, 8), (15, 12), (21, 7), (16, 18), (9, 19)), fill=W)
        if old: im = im.transpose(Image.FLIP_LEFT_RIGHT); d = ImageDraw.Draw(im)
    elif cid == "CRWN":
        d.polygon(p((2, 6), (8, 13), (13, 3), (18, 13), (24, 6), (22, 20), (4, 20)), fill=W); d.rectangle(box(4, 21.5, 22, 24), fill=W)
        if old:
            d.rectangle(box(0, 0, 26, 8), fill=0); d.ellipse(box(11, 3, 15, 7), fill=W)
    elif cid == "FDOM":
        d.polygon(p((3, 2), (23, 2), (23, 14), (13, 25), (3, 14)), fill=W)
        d.polygon(p((6, 5), (13, 5), (13, 20), (6, 13)) if not old else p((13, 5), (20, 5), (20, 13), (13, 20)), fill=0)
    small = im.resize((L, L), Image.BOX).point(lambda v: 255 if v > 118 else 0)
    out = Image.new("RGBA", (L, L), (255, 255, 255, 0))
    out.putalpha(small)
    return out


atlas = Image.new("RGBA", (L * len(COMP), L * 2), (255, 255, 255, 0))
for i, c in enumerate(COMP):
    atlas.paste(logo(c["id"]), (i * L, 0))
    atlas.paste(logo(c["id"], True), (i * L, L))
atlas.save(os.path.join(ART, "logos.png"))

# ---------------------------------------------------------------- signatures (92x26)
SW, SH = 92, 26
fonts = sorted(glob.glob(os.path.join(FONTDIR, "*.ttf")))
skip = ("reenie", "nanum", "permanent", "rock-salt", "caveat", "shadows")
sig = [f for f in fonts if not os.path.basename(f).startswith(skip)]


def draw_sig(name, font, slant, flourish, weight, rnd):
    short = name.replace("Dr. ", "")
    parts = short.split(" ")
    style = rnd.randint(0, 2)
    if len(short) > 11 and style == 1: style = 0
    txt = [parts[0][0] + ". " + parts[-1], short, parts[0][0] + parts[-1]][style]
    K = 6
    size = 30 * K
    while True:
        f = ImageFont.truetype(font, size)
        bb = f.getbbox(txt)
        w, h = bb[2] - bb[0], bb[3] - bb[1]
        if w <= (SW - 16) * K and h <= (SH - 5) * K: break
        size -= K
    im = Image.new("L", (SW * K, SH * K), 0)
    d = ImageDraw.Draw(im)
    ox, oy = (SW * K - w) // 2 - bb[0], (SH * K - h) // 2 - bb[1] - K
    d.text((ox, oy), txt, font=f, fill=255, stroke_width=weight, stroke_fill=255)
    if flourish == 1:
        pts = [(K * (12 + t * 72 / 30), K * (22.5 - 3.5 * math.sin(t / 30 * math.pi))) for t in range(31)]
        d.line(pts, fill=255, width=int(K * .95))
    elif flourish == 2:
        pts = [(K * (60 + 22 * math.cos(a / 10)), K * (15 + 8 * math.sin(a / 10) + a * .05)) for a in range(-8, 58)]
        d.line(pts, fill=255, width=int(K * .85))
    elif flourish == 3:
        d.line([(K * 10, K * 24), (K * 80, K * 21), (K * 30, K * 25)], fill=255, width=int(K * .95))
    im = im.transform(im.size, Image.AFFINE, (1, slant, -slant * SH * K / 2, 0, 1, 0), Image.BICUBIC)
    sm = im.resize((SW, SH), Image.BOX)
    a = sm.point(lambda v: 255 if v > 118 else (150 if v > 62 else 0))
    out = Image.new("RGBA", (SW, SH), (255, 255, 255, 0))
    out.putalpha(a)
    return out


people = [(c["id"], j, o["name"]) for c in COMP for j, o in enumerate(c["officers"] + [c["former"]])]
COLS = 9  # three officers per row: genuine, forged hand, forged detail
rows = math.ceil(len(people) / 3)
sheet = Image.new("RGBA", (SW * COLS, SH * rows), (255, 255, 255, 0))
index = {}
for i, (cid, j, name) in enumerate(people):
    rnd = random.Random(name)
    k = i % len(sig)
    slant, fl, wt = rnd.uniform(-.05, .3), rnd.randint(1, 3), rnd.choice([1, 2, 3])
    st = rnd.getstate()
    good = draw_sig(name, sig[k], slant, fl, wt, rnd)
    rnd.setstate(st)
    bad = draw_sig(name, sig[(k + 11) % len(sig)], -slant - .12, rnd.choice([0, fl % 3 + 1]), wt, rnd)
    rnd.setstate(st)
    subtle = draw_sig(name, sig[k], slant - .38, 0, wt, rnd)  # right hand, wrong slant, missing flourish
    cx, cy = (i % 3) * 3 * SW, (i // 3) * SH
    for n, im in enumerate((good, bad, subtle)):
        sheet.paste(im, (cx + n * SW, cy))
    index[f"{cid}:{j}"] = [i % 3 * 3, i // 3]
sheet.save(os.path.join(ART, "signatures.png"))
json.dump(index, open(os.path.join(ROOT, "data", "signatures.json"), "w"))

# ---------------------------------------------------------------- UV watermarks (64x64)
M = 40  # drawn on a 64-unit grid, output at 40 px


def mark(kind):
    im = Image.new("L", (64 * S, 64 * S), 0)
    d = ImageDraw.Draw(im)
    W = 255
    lw = 3 * S
    if kind == "BIO":
        for i in range(0, 60):
            a = i / 60 * math.pi * 3
            for s in (0, math.pi):
                x = 32 + 14 * math.sin(a + s); d.ellipse(box(x - 2, i + 1, x + 2, i + 5), fill=W)
            if i % 7 == 3: x = abs(14 * math.sin(a)); d.rectangle(box(32 - x, i + 2, 32 + x, i + 3.6), fill=W)
    elif kind == "TECH":
        d.rectangle(box(16, 16, 48, 48), outline=W, width=lw); d.rectangle(box(25, 25, 39, 39), fill=W)
        for o in (20, 28, 34, 42):
            d.rectangle(box(o, 5, o + 2.5, 16), fill=W); d.rectangle(box(o, 48, o + 2.5, 59), fill=W)
            d.rectangle(box(5, o, 16, o + 2.5), fill=W); d.rectangle(box(48, o, 59, o + 2.5), fill=W)
    elif kind == "SHIP":
        d.ellipse(box(26, 4, 38, 16), outline=W, width=lw); d.rectangle(box(30, 15, 34, 56), fill=W)
        d.rectangle(box(20, 21, 44, 25), fill=W); d.arc(box(10, 20, 54, 60), 10, 170, fill=W, width=4 * S)
        d.polygon(p((6, 44), (18, 42), (9, 32)), fill=W); d.polygon(p((58, 44), (46, 42), (55, 32)), fill=W)
    elif kind == "ENRG":
        d.polygon(p((36, 3), (14, 36), (29, 36), (24, 61), (50, 25), (34, 25)), fill=W)
    elif kind == "FOOD":
        d.line(p((32, 60), (32, 10)), fill=W, width=lw)
        for k in range(5):
            y = 14 + k * 8
            for s in (-1, 1):
                d.polygon(p((32, y + 8), (32 + s * 12, y - 2), (32 + s * 13, y + 5), (32 + s * 5, y + 12)), fill=W)
        d.ellipse(box(28, 3, 36, 14), fill=W)
    elif kind == "BANK":
        d.polygon(p((32, 5), (58, 20), (6, 20)), fill=W)
        for x in (11, 23, 35, 47): d.rectangle(box(x, 24, x + 6, 48), fill=W)
        d.rectangle(box(6, 52, 58, 58), fill=W)
    elif kind == "SEAL":  # the enforcement division's own mark: only on planted paper
        d.ellipse(box(2, 2, 62, 62), outline=W, width=lw); d.ellipse(box(8, 8, 56, 56), outline=W, width=S)
        d.polygon(p((32, 14), (36, 22), (52, 18), (46, 32), (37, 34), (40, 48), (32, 42), (24, 48), (27, 34), (18, 32), (12, 18), (28, 22)), fill=W)
    sm = im.resize((M, M), Image.BOX).point(lambda v: 255 if v > 110 else 0)
    out = Image.new("RGBA", (M, M), (255, 255, 255, 0)); out.putalpha(sm)
    return out


KINDS = ["BIO", "TECH", "SHIP", "ENRG", "FOOD", "BANK", "SEAL"]
wm = Image.new("RGBA", (M * len(KINDS), M), (255, 255, 255, 0))
for i, k in enumerate(KINDS): wm.paste(mark(k), (i * M, 0))
wm.save(os.path.join(ART, "watermarks.png"))
print("logos", atlas.size, "sigs", sheet.size, "marks", wm.size)
