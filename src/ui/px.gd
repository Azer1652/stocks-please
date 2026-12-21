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


static func f(n: String) -> FontFile:
	if not _fonts.has(n): _fonts[n] = load("res://assets/fonts/%s.fnt" % n)
	return _fonts[n]


static func tex(n: String) -> Texture2D:
	# keep a reference: a canvas draw command does not hold on to its texture
	if not _tex.has(n): _tex[n] = load("res://assets/art/%s.png" % n)
	return _tex[n]


static func width(n: String, s: String) -> int:
	var ft := f(n)
	return int(ft.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, ft.fixed_size).x)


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


static func dim(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)
