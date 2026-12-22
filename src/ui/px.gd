class_name Px
## Pixel-exact text and boxes on a 640x360 canvas.

const INK := Color("2a2430")
const FAINT := Color("8b8172")
const PAPER := Color("e9dfc6")
const PAPER_LO := Color("cfc3a6")
const RED := Color("c0302a")
const GREEN := Color("2f7a48")
const BLUE_INK := Color("26357c")
const CRT := Color("6dffa6")
const CRT_DIM := Color("2f9a62")
const CRT_DARK := Color("0d3a26")
const CRT_BG := Color("04140d")
const AMBER := Color("ffc14a")
const HOT := Color("ff4b3e")
const LCD := Color("b9cf7e")
const LCD_INK := Color("222c12")

static var _fonts := {}
static var _tex := {}
static var _widths := {}       # measured text and wrapped lines: the same strings come back every frame
static var _wraps := {}


static func f(n: String) -> FontFile:
	if not _fonts.has(n): _fonts[n] = load("res://assets/fonts/%s.fnt" % n)
	return _fonts[n]


static func tex(n: String) -> Texture2D:
	# keep a reference: a canvas draw command does not hold on to its texture
	if not _tex.has(n): _tex[n] = load("res://assets/art/%s.png" % n)
	return _tex[n]


static func forget() -> void:
	_fonts.clear()
	_tex.clear()
	_widths.clear()
	_wraps.clear()


static func width(n: String, s: String) -> int:
	var k := [n, s]
	if not _widths.has(k):
		if _widths.size() > 3000: _widths.clear()
		var ft := f(n)
		_widths[k] = int(ft.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, ft.fixed_size).x)
	return _widths[k]


static func height(n: String) -> int:
	return f(n).fixed_size


## Draw text with its top-left (or top-centre / top-right for align 1 / 2) at pos.
static func text(ci: CanvasItem, n: String, pos: Vector2, s: String, col := INK, align := 0) -> int:
	var ft := f(n)
	var w := width(n, s)
	var p := pos.round()
	if align == 1: p.x -= w / 2
	elif align == 2: p.x -= w
	ci.draw_string(ft, p + Vector2(0, ft.get_ascent(ft.fixed_size)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, ft.fixed_size, col)
	return w


static func lines(n: String, s: String, w: float) -> PackedStringArray:
	var k := [n, s, w]
	if not _wraps.has(k):
		if _wraps.size() > 600: _wraps.clear()
		_wraps[k] = _wrap(n, s, w)
	return _wraps[k]


static func _wrap(n: String, s: String, w: float) -> PackedStringArray:
	var out := PackedStringArray()
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" "):
			var next := word if line == "" else line + " " + word
			if width(n, next) > w and line != "":
				out.append(line)
				line = word
			else: line = next
		out.append(line)
	return out


## Wrapped text; returns the height used.
static func para(ci: CanvasItem, n: String, pos: Vector2, s: String, w: float, col: Color, lead := 0) -> int:
	var lh := height(n) + lead
	var y := 0
	for l in lines(n, s, w):
		text(ci, n, pos + Vector2(0, y), l, col)
		y += lh
	return y


static func box(ci: CanvasItem, r: Rect2, fill: Color, edge := Color.TRANSPARENT) -> void:
	r = Rect2(r.position.round(), r.size.round())
	ci.draw_rect(r, fill)
	if edge.a > 0.0: frame(ci, r, edge)


static func frame(ci: CanvasItem, r: Rect2, c: Color) -> void:
	r = Rect2(r.position.round(), r.size.round())
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), c)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), c)
	ci.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), c)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), c)


static func dash(ci: CanvasItem, a: Vector2, w: float, c: Color, on := 3, off := 2) -> void:
	var x := 0.0
	while x < w:
		ci.draw_rect(Rect2(a.x + x, a.y, minf(on, w - x), 1), c)
		x += on + off


## A one-pixel pen stroke through points, stepped pixel by pixel so it never breaks up.
static func pen(ci: CanvasItem, pts: PackedVector2Array, c: Color, thick := 1) -> void:
	var last := Vector2(-9999, -9999)
	for i in range(1, pts.size()):
		var a := pts[i - 1].round()
		var b := pts[i].round()
		var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		for k in n + 1:
			var p := a.lerp(b, float(k) / maxi(1, n)).round()
			if p == last: continue
			last = p
			ci.draw_rect(Rect2(p, Vector2(1, thick)), c)


static func dim(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


## A sheet of paper with shadow, fibre and edges.
static func sheet(ci: CanvasItem, r: Rect2, col := PAPER, seed_x := 0) -> void:
	r = Rect2(r.position.round(), r.size.round())
	ci.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.4))
	ci.draw_rect(r, col)
	var g := tex("grain")
	var y := 0.0
	while y < r.size.y:
		var h := minf(220.0, r.size.y - y)
		var x := 0.0
		while x < r.size.x:
			var w := minf(260.0, r.size.x - x)
			ci.draw_texture_rect_region(g, Rect2(r.position + Vector2(x, y), Vector2(w, h)), Rect2(seed_x % 8, 0, w, h))
			x += 260.0
		y += 220.0
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.35))
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(0.4, 0.33, 0.2, 0.6))
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), Color(0.4, 0.33, 0.2, 0.4))
