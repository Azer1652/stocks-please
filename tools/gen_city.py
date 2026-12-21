"""The view: a foggy financial district in four lights, plus the hand cursors. usage: python tools/gen_city.py"""
import os, random
from PIL import Image, ImageDraw
ART = os.path.join(os.path.dirname(__file__), "..", "assets", "art")
W, H = 240, 200
STATES = {  # sky top, sky bottom, far, mid, near, lit window colour, share lit
    "morning": ((96, 112, 132), (150, 160, 170), (118, 131, 147), (88, 101, 119), (52, 62, 78), (232, 206, 150), .10),
    "market": ((128, 142, 158), (176, 184, 190), (146, 157, 169), (112, 124, 140), (70, 80, 96), (236, 222, 180), .05),
    "dusk": ((74, 52, 84), (222, 122, 78), (156, 90, 88), (98, 58, 76), (46, 32, 54), (255, 196, 110), .30),
    "night": ((8, 11, 28), (26, 32, 58), (20, 26, 50), (13, 17, 36), (6, 8, 19), (255, 190, 100), .34),
}
def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
BAY = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
for name, (top, bot, far, mid, near, lit, share) in STATES.items():
    im = Image.new("RGB", (W, H)); px = im.load()
    for y in range(H):
        for x in range(W):
            t = min(1, max(0, y / (H * .8) + (BAY[y % 4][x % 4] / 16 - .5) * .12)); t = round(t * 9) / 9
            px[x, y] = lerp(top, bot, t)
    d = ImageDraw.Draw(im); rnd = random.Random(11); lamp = random.Random(5)
    for layer, (col, base, hmin, hmax, wmin, wmax) in enumerate(((far, 200, 60, 130, 14, 30), (mid, 200, 40, 100, 16, 34), (near, 200, 12, 58, 22, 46))):
        x = -8
        while x < W:
            w = rnd.randint(wmin, wmax); h = rnd.randint(hmin, hmax); y0 = base - h
            d.rectangle([x, y0, x + w, H], fill=col)
            style = rnd.randint(0, 3)
            if style == 0: d.rectangle([x + w // 2 - 3, y0 - 7, x + w // 2 + 3, y0], fill=col); d.line([(x + w // 2, y0 - 18), (x + w // 2, y0)], fill=col)
            elif style == 1: d.polygon([(x, y0), (x + w, y0), (x + w, y0 - rnd.randint(4, 12))], fill=col)
            elif style == 2: d.rectangle([x + 3, y0 - 4, x + w - 3, y0], fill=col)
            sx, sy = (3, 4) if layer < 2 else (5, 6)
            lc = lerp(col, lit, (.45, .75, 1)[layer])
            for wy in range(y0 + 4, H, sy):
                run = lamp.random() < .12
                for wx in range(x + 2, x + w - 2, sx):
                    if lamp.random() < share * (3 if run else .8): d.rectangle([wx, wy, wx + (0 if layer < 2 else 1), wy + (0 if layer < 2 else 1)], fill=lc)
                    elif layer == 2 and lamp.random() < .5: d.point((wx, wy), fill=lerp(col, (0, 0, 0), .25))
            x += w + rnd.randint(-2, 5 if layer else 8)
        fog = lerp(bot, col, .55)  # fog pooling between layers
        for y in range(H - 50, H):
            for x in range(W):
                if BAY[y % 4][x % 4] / 16 < (y - (H - 50)) / 50 * (.55 if layer < 2 else 0): im.putpixel((x, y), fog)
    im.quantize(40).convert("RGB").save(os.path.join(ART, f"city_{name}.png"), optimize=True)

HANDS = {
"point": """
....XX..........
...XooX.........
...XooX.........
...XooX.........
...XooXXX.......
...XooXooXXX....
...XooXooXooXX..
XX.XooXooXooXoX.
XooXooooooooXoX.
XoooXoooooooooX.
.XooooooooooooX.
..XoooooooooooX.
..XooooooooooX..
...XoooooooooX..
....XooooooooX..
....XXXXXXXXXX..""",
"grab": """
................
................
................
....XX.XX.XX....
...XooXooXooXX..
...XooXooXooXoX.
...XooooooooXoX.
..XXooooooooooX.
.XoXooooooooooX.
.XoooooooooooX..
.XoooooooooooX..
..XooooooooooX..
...XoooooooooX..
....XooooooooX..
....XXXXXXXXXX..
................""",
"open": """
......XX........
...XXXooXXX.....
..XooXooXooX....
..XooXooXooXXX..
...XooXooXooXoX.
...XooXooXooXoX.
XX..XoooooooXoX.
XooXXoooooooooX.
XoooXoooooooooX.
.XooooooooooooX.
..XoooooooooooX.
..XooooooooooX..
...XoooooooooX..
....XooooooooX..
....XXXXXXXXXX..
................"""}
for n, art in HANDS.items():
    rows = art.strip("\n").split("\n"); im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c == "X": im.putpixel((x, y), (18, 14, 16, 255))
            elif c == "o": im.putpixel((x, y), (236, 214, 188, 255) if x < 12 else (206, 176, 150, 255))
    im.resize((48, 48), Image.NEAREST).save(os.path.join(ART, f"cur_{n}.png"))
