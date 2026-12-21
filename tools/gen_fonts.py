"""Convert X11 bitmap fonts (.pcf.gz) to BMFont .fnt + .png so Godot draws them pixel-exact.

usage: python tools/gen_fonts.py <x11 font dir>     (Debian: xfonts-base, xfonts-75dpi)
"""
import gzip, os, sys, tempfile
import freetype
from PIL import Image

SRC = sys.argv[1] if len(sys.argv) > 1 else "/usr/share/fonts/X11"
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "fonts")
FONTS = {
    "fix4x6": "misc/4x6-ISO8859-1", "fix5x7": "misc/5x7-ISO8859-1", "fix5x8": "misc/5x8-ISO8859-1",
    "fix6x10": "misc/6x10-ISO8859-1", "fix6x13": "misc/6x13-ISO8859-1", "fix6x13b": "misc/6x13B-ISO8859-1",
    "fix7x13b": "misc/7x13B-ISO8859-1", "fix8x13b": "misc/8x13B-ISO8859-1", "fix10x20": "misc/10x20-ISO8859-1",
    "tim8": "75dpi/timR08-ISO8859-1", "tim10": "75dpi/timR10-ISO8859-1", "tim10b": "75dpi/timB10-ISO8859-1",
    "tim10i": "75dpi/timI10-ISO8859-1", "tim12b": "75dpi/timB12-ISO8859-1", "tim14b": "75dpi/timB14-ISO8859-1",
    "tim18b": "75dpi/timB18-ISO8859-1", "tim24b": "75dpi/timB24-ISO8859-1",
    "helv8": "75dpi/helvR08-ISO8859-1", "helv8b": "75dpi/helvB08-ISO8859-1", "helv10b": "75dpi/helvB10-ISO8859-1",
    "helv12b": "75dpi/helvB12-ISO8859-1", "helv14b": "75dpi/helvB14-ISO8859-1", "helv24b": "75dpi/helvB24-ISO8859-1",
    "cour8": "75dpi/courR08-ISO8859-1", "cour8b": "75dpi/courB08-ISO8859-1", "cour10": "75dpi/courR10-ISO8859-1",
    "cour10b": "75dpi/courB10-ISO8859-1", "cour12b": "75dpi/courB12-ISO8859-1", "cour14b": "75dpi/courB14-ISO8859-1",
}
CHARS = list(range(32, 127)) + list(range(161, 256))


def convert(name, rel):
    path = os.path.join(SRC, rel + ".pcf.gz")
    with tempfile.NamedTemporaryFile(suffix=".pcf", delete=False) as t:
        t.write(gzip.open(path).read())
    face = freetype.Face(t.name)
    face.select_size(0)
    asc = face.size.ascender >> 6
    desc = -(face.size.descender >> 6)
    glyphs, x, y, rowh, W = [], 1, 1, 0, 256
    for c in CHARS:
        if not face.get_char_index(c):
            continue
        face.load_char(chr(c), freetype.FT_LOAD_RENDER | freetype.FT_LOAD_TARGET_MONO)
        g = face.glyph
        b = g.bitmap
        w, h = b.width, b.rows
        if x + w + 1 > W:
            x, y, rowh = 1, y + rowh + 1, 0
        glyphs.append((c, x, y, w, h, g.bitmap_left, asc - g.bitmap_top, g.advance.x >> 6, bytes(b.buffer), b.pitch))
        x += w + 1
        rowh = max(rowh, h)
    H = y + rowh + 1
    img = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    px = img.load()
    for c, gx, gy, w, h, *_, buf, pitch in glyphs:
        for j in range(h):
            for i in range(w):
                if buf[j * pitch + (i >> 3)] & (0x80 >> (i & 7)):
                    px[gx + i, gy + j] = (255, 255, 255, 255)
    img.save(os.path.join(OUT, name + ".png"))
    with open(os.path.join(OUT, name + ".fnt"), "w") as f:
        f.write(f'info face="{name}" size={asc+desc} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0\n')
        f.write(f"common lineHeight={asc+desc} base={asc} scaleW={W} scaleH={H} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4\n")
        f.write(f'page id=0 file="{name}.png"\nchars count={len(glyphs)}\n')
        for c, gx, gy, w, h, ox, oy, adv, *_ in glyphs:
            f.write(f"char id={c} x={gx} y={gy} width={w} height={h} xoffset={ox} yoffset={oy} xadvance={adv} page=0 chnl=15\n")
    os.unlink(t.name)


for n, r in FONTS.items():
    convert(n, r)
print("fonts:", len(FONTS))
