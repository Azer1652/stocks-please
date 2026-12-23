class_name Paper
extends Node2D
## Anything flat that lies on the desk. One node draws all kinds, in three lights:
## PLAIN, UV (only what fluoresces) and LOUPE (adds print too small for the naked eye).

enum { PLAIN, UV, LOUPE }

const SIZES := {"fax": Vector2(134, 172), "memo": Vector2(150, 176), "sheet": Vector2(118, 104), "orders": Vector2(140, 120), "news": Vector2(164, 122),
	"note": Vector2(122, 84), "book": Vector2(54, 70), "open_book": Vector2(262, 178)}
const LEFT_TABS := ["RULES", "CONTACTS", "MARKS"]

var kind := "fax"
var size := Vector2(134, 172)
var tip := {}
var data := {}
var mode := PLAIN
var fields := {}              # "fax.ticker" -> Rect2, filled while drawing
var circled := ""
var ink := 1.0                 # how much of the circle has been drawn
var lift := 0.0               # 0 on the desk, 1 in the hand
var tint := Color.WHITE
var tab := "RULES"
var spread := 0
var hot := ""                 # field under the pen
var born := 0.0
var _seed := 0
var _key := 0


static func make(k: String, t := {}, d := {}) -> Paper:
	var p := Paper.new()
	p.kind = k
	p.tip = t
	p.data = d
	p.size = SIZES[k]
	p._seed = hash([k, t.get("id", ""), d.get("t", "")])
	if k == "orders": p.size.y = 30 + p._orders_height()
	return p


## Redraw only if something visible on the sheet changed; moving it does not count.
func refresh() -> void:
	var k := hash([kind, tip.get("id", ""), mode, circled, snappedf(ink, 0.04), hot, snappedf(lift, 0.05), tab, spread, size, tip.get("torn", false)])
	if k == _key: return
	_key = k
	queue_redraw()


func rect() -> Rect2:
	return Rect2(position, size)


func ghost_of(o: Paper) -> void:
	position = o.position
	visible = o.visible
	kind = o.kind; size = o.size; tip = o.tip; data = o.data; tab = o.tab; spread = o.spread; circled = o.circled; ink = o.ink; _seed = o._seed


func field_at(local: Vector2) -> String:
	var best := ""
	var area := 1e9
	for k: String in fields:
		var r: Rect2 = fields[k].grow(2)
		if r.has_point(local) and r.get_area() < area:
			best = k
			area = r.get_area()
	return best


## For a finger: the field under it, or else the closest one within reach.
func field_near(local: Vector2, reach: float, prefix := "") -> String:
	var best := field_at(local)
	if best != "" and best.begins_with(prefix): return best
	best = ""
	for k: String in fields:
		var r: Rect2 = fields[k]
		var d := local.distance_to(local.clamp(r.position, r.end))
		if k.begins_with(prefix) and d < reach:
			reach = d
			best = k
	return best


## What somebody meant by a line on this sheet, in its own coordinates: a dab, a ring, or a stroke through
## or under something. Fingers slip, rings stay open and strokes start too early, so it asks what fits best.
## Empty when nothing is near enough.
func aimed_at(line: PackedVector2Array) -> String:
	var box := Rect2(line[0], Vector2.ZERO)
	var far := 0.0
	for i in range(1, line.size()):
		box = box.expand(line[i])
		far += line[i].distance_to(line[i - 1])
	var best := ""
	var cost := INF
	if maxf(box.size.x, box.size.y) < 9.0:      # a dab, perhaps a sliding one
		var p := box.get_center()
		for k: String in fields:
			var r: Rect2 = fields[k].grow(1)
			var c := p.distance_to(p.clamp(r.position, r.end)) + r.get_area() * 1e-5
			if c < minf(cost, 11.0):
				cost = c
				best = k
	elif line[0].distance_to(line[-1]) < far * 0.85:      # a ring, or most of one
		for k: String in fields:
			var r: Rect2 = fields[k]
			var ring_there := Rect2(r.get_center() - r.size * 0.575, r.size * 1.15).grow(5)
			var both := ring_there.intersection(box).get_area()
			var c := 1.0 - both / maxf(1.0, ring_there.get_area() + box.get_area() - both)
			if c < minf(cost, 0.93) or (best == "" and r.grow(4).has_point(box.get_center())):
				cost = c
				best = k
	else:      # through it, or under it
		var y := box.get_center().y
		for k: String in fields:
			var r: Rect2 = fields[k]
			var on := 0
			for p: Vector2 in line:
				if r.grow_individual(8, 5, 8, 7).has_point(p): on += 1
			if on < line.size() * 0.6: continue
			var c := maxf(0.0, y - r.end.y) if y > r.position.y + 3.0 else 4.0 + r.position.y + 3.0 - y
			if c + r.get_area() * 1e-5 < cost:
				cost = c + r.get_area() * 1e-5
				best = k
	return best


func _draw() -> void:
	fields.clear()
	if mode == UV:
		_draw_uv()
		return
	if mode == PLAIN:
		var o := Vector2(2, 3).lerp(Vector2(7, 10), lift)
		draw_rect(Rect2(o, size), Color(0, 0, 0, 0.38 - 0.12 * lift))
	call("_" + kind)
	if circled != "" and fields.has(circled): _circle(fields[circled])
	elif hot != "" and fields.has(hot): Px.dash(self, fields[hot].position + Vector2(0, fields[hot].size.y + 1), fields[hot].size.x, Color(Px.RED, 0.7), 2, 2)


func _sheet_of(col: Color, edge := Color("a8987a"), grain := 1.0) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), col)
	draw_texture_rect_region(Px.tex("grain"), Rect2(Vector2.ZERO, size), Rect2(Vector2(_seed % 2, 0), size), Color(1, 1, 1, grain))
	draw_rect(Rect2(0, size.y - 1, size.x, 1), Px.dim(edge, 0.8))
	draw_rect(Rect2(size.x - 1, 0, 1, size.y), Px.dim(edge, 0.55))
	draw_rect(Rect2(0, 0, size.x, 1), Color(1, 1, 1, 0.35))


func _field(id: String, font: String, pos: Vector2, s: String, col := Px.INK, align := 0) -> void:
	var w := Px.text(self, font, pos, s, col, align)
	fields[id] = Rect2(pos - Vector2(w if align == 2 else (w / 2 if align == 1 else 0), 0), Vector2(w, Px.height(font)))


func _circle(r: Rect2) -> void:
	var pts := ring(r)
	pts.resize(clampi(ceili(pts.size() * ink), 2, pts.size()))
	Px.pen(self, pts, Px.RED, 2)


func ring(r: Rect2) -> PackedVector2Array:
	r = r.grow_individual(5, 3, 5, 3)
	var pts := PackedVector2Array()
	for i in 27:
		var a := -2.2 + i / 26.0 * TAU * 1.08
		var k := 1.0 + 0.05 * sin(i * 1.7 + _seed % 7) + (0.06 if i > 22 else 0.0)
		pts.append((r.get_center() + Vector2(cos(a) * r.size.x * 0.52, sin(a) * r.size.y * 0.56) * k).round())
	return pts


# ---------------------------------------------------------------- documents
func _fax() -> void:
	var x := 9
	_sheet_of(Color("e4e2da"), Color("9a9688"), 0.8)
	for y in range(0, int(size.y), 4): draw_rect(Rect2(0, y, size.x, 1), Color(0.2, 0.2, 0.3, 0.025))
	for i in range(0, int(size.x), 6): draw_colored_polygon(PackedVector2Array([Vector2(i, size.y), Vector2(i + 3, size.y - 2), Vector2(i + 6, size.y)]), Color(0, 0, 0, 0.5))
	var f: Dictionary = tip.fax
	var thin := Color("4a4654")
	_field("fax.sent", "fix5x7", Vector2(x, 5), String(f.sent), thin)
	_field("fax.number", "fix5x7", Vector2(size.x - 8, 5), String(f.number), thin, 2)
	Px.dash(self, Vector2(6, 15), size.x - 12, thin, 1, 1)
	Px.text(self, "fix4x6", Vector2(x, 21), "SOURCE", Px.FAINT)
	_field("fax.source", "fix6x10", Vector2(x + 32, 18), f.source)
	Px.text(self, "fix4x6", Vector2(x, 33), "COMPANY", Px.FAINT)
	Px.text(self, "fix4x6", Vector2(size.x - 8, 33), "REF " + tip.id, Px.FAINT, 2)
	_field("fax.company", "fix6x10", Vector2(x, 40), f.company)
	Px.text(self, "fix4x6", Vector2(x, 54), "TICKER", Px.FAINT)
	_field("fax.ticker", "fix10x20", Vector2(x, 60), f.ticker)
	var up: bool = f.action > 0
	var ab := Rect2(size.x - 62, 58, 54, 22)
	draw_rect(ab, Color("23202a"))
	Px.text(self, "fix6x13", Vector2(ab.position.x + 7, 63), "LONG" if up else "SHORT", Color("e4e2da"))
	var c := Vector2(ab.end.x - 9, 69)
	var s := -1.0 if up else 1.0
	draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -3 * s), c + Vector2(4, -3 * s), c + Vector2(0, 4 * s)]), Color("e4e2da"))
	fields["fax.action"] = ab
	Px.text(self, "fix4x6", Vector2(x, 86), "NEWS", Px.FAINT)
	var y := 93
	var top := y
	var ef := "fix6x10" if Px.lines("fix6x10", f.event, size.x - 18).size() <= 2 else "fix5x8"      # room for two lines
	for l in Px.lines(ef, f.event, size.x - 18):
		Px.text(self, ef, Vector2(x, y), l, Px.INK)
		y += 10
	fields["fax.event"] = Rect2(x, top, size.x - 18, y - top)
	Px.text(self, "fix4x6", Vector2(x, 121), "OUT ON", Px.FAINT)
	_field("fax.due", "fix6x13", Vector2(x + 32, 116), f.due)
	Px.dash(self, Vector2(6, 133), size.x - 12, thin, 1, 1)
	Px.para(self, "fix5x7", Vector2(x, 139), f.line, size.x - 16, thin, 2)


func _memo() -> void:
	var m: Dictionary = tip.memo
	_sheet_of(Px.PAPER)
	if _seed % 3 == 0: draw_texture(Px.tex("coffee"), Vector2(96, 60))
	var co: Dictionary = Db.by_id[tip.company]
	draw_texture_rect_region(Px.tex("logos"), Rect2(8, 7, 26, 26), Rect2(co.index * 26, m.logo * 26, 26, 26), Color("3a3350"))
	fields["memo.logo"] = Rect2(8, 7, 26, 26)
	var nf := "tim12b" if Px.width("tim12b", m.name) < 108 else "tim10b"
	Px.text(self, nf, Vector2(39, 7 if nf == "tim12b" else 9), m.name, Color("3a3350"))
	_field("memo.address", "helv8", Vector2(39, 22), m.address, Color("5b5468"))
	draw_rect(Rect2(8, 36, size.x - 16, 1), Color("3a3350"))
	Px.text(self, "fix4x6", Vector2(8, 40), "INTERNAL  " + String(m.date), Px.FAINT)
	Px.text(self, "fix4x6", Vector2(size.x - 8, 40), "REF " + tip.id, Px.FAINT, 2)
	_field("memo.subject", "tim10b", Vector2(8, 48), "Re: " + String(m.subject))
	var h := Px.para(self, "tim10", Vector2(8, 62), m.body, size.x - 15, Px.INK, -1)
	fields["memo.body"] = Rect2(8, 62, size.x - 16, h)
	var cell: Array = Db.signatures[m.sig]
	draw_texture_rect_region(Px.tex("signatures"), Rect2(6, 128, 92, 26), Rect2((cell[0] + m.sigvar) * 92, cell[1] * 26, 92, 26), Px.BLUE_INK)
	fields["memo.sig"] = Rect2(8, 128, 88, 25)
	if mode == LOUPE:
		draw_set_transform(Vector2(8, 154), 0, Vector2(0.34, 0.34))
		var s := ""
		while s.length() < 40: s += m.micro + " "
		Px.text(self, "fix6x10", Vector2(0, -3), s.left(44), Color("3a3350"))
		draw_set_transform(Vector2.ZERO)
	else: Px.dash(self, Vector2(8, 155), 90, Color("5b5468"), 2, 1)
	fields["memo.micro"] = Rect2(8, 154, 90, 3)
	_field("memo.officer", "helv8b", Vector2(8, 157), m.officer)
	Px.text(self, "helv8", Vector2(8, 165), m.title, Color("5b5468"))
	fields["memo.mark"] = Rect2(102, 128, 40, 40)
	if tip.get("torn", false): _tape()


func _tape() -> void:
	for r: Rect2 in [Rect2(30, 85, 34, 9), Rect2(92, 82, 34, 9), Rect2(70, 20, 9, 26), Rect2(71, 128, 9, 26)]:
		draw_rect(r, Color(0.96, 0.92, 0.72, 0.26))
		Px.frame(self, r, Color(1, 1, 1, 0.12))


func _sheet() -> void:
	_sheet_of(Color("dfe6d8"), Color("93a08a"))
	for y in range(30, int(size.y) - 6, 13): draw_rect(Rect2(6, y, size.x - 12, 1), Color(0.3, 0.5, 0.35, 0.22))
	Px.text(self, "tim10b", Vector2(8, 5), "Schedule C")
	Px.text(self, "fix4x6", Vector2(size.x - 7, 8), "REF " + tip.id, Px.FAINT, 2)
	Px.text(self, "fix4x6", Vector2(8, 20), "TAKINGS, THOUSANDS", Px.FAINT)
	var y := 31
	for r: Array in tip.sheet.rows:
		Px.text(self, "tim10", Vector2(10, y), r[0], Px.INK)
		Px.text(self, "fix6x10", Vector2(size.x - 10, y + 2), str(int(r[1])), Px.INK, 2)
		y += 13
	fields["sheet.rows"] = Rect2(8, 31, size.x - 16, 52)
	draw_rect(Rect2(size.x - 44, y, 36, 1), Px.INK)
	Px.text(self, "tim10b", Vector2(10, y + 3), "Total", Px.INK)
	_field("sheet.total", "fix6x10", Vector2(size.x - 10, y + 5), str(int(tip.sheet.total)), Px.INK, 2)


func _news() -> void:
	_sheet_of(Color("d9d5ca"), Color("8e897c"))
	Px.text(self, "tim14b", Vector2(size.x / 2, 5), "The Morning Courier", Color("2b2730"), 1)
	draw_rect(Rect2(6, 23, size.x - 12, 1), Px.INK)
	Px.text(self, "fix4x6", Vector2(8, 26), Cal.full(int(data.day)), Color("5b5660"))
	Px.text(self, "fix4x6", Vector2(size.x - 8, 26), "RAIN. 30p", Color("5b5660"), 2)
	draw_rect(Rect2(6, 33, size.x - 12, 1), Px.INK)
	var y := 36
	for h: Dictionary in data.paper:
		var stale: bool = not h.real and "thurlow" in Game.owned
		for l in Px.lines("tim10b", h.t, size.x - 16):
			var w := Px.text(self, "tim10b", Vector2(8, y), l, Color("1f1b24"))
			if stale: Px.pen(self, PackedVector2Array([Vector2(5, y + 8), Vector2(9 + w * 0.5, y + 5), Vector2(11 + w, y + 7)]), Px.BLUE_INK)
			y += 11
		y += Px.para(self, "tim8", Vector2(8, y), h.s, size.x - 16, Color("3f3a45"), -1) + 4
	draw_rect(Rect2(40, y - 1, size.x - 80, 1), Color("8e897c"))
	Px.text(self, "tim8", Vector2(size.x / 2, y + 1), data.fluff.left(1).to_upper() + data.fluff.substr(1).to_lower(), Color("5b5660"), 1)
	size.y = maxf(y + 14, 100)


func _note() -> void:
	_sheet_of(Color("e8d98e"), Color("a8964a"))
	Px.text(self, "cour10b", Vector2(8, 6), "BURN AFTER READING", Px.RED)
	Px.para(self, "cour10", Vector2(8, 22), data.text, size.x - 14, Px.INK, 0)


func _orders_lines() -> Array:
	var out: Array = []
	for r: Dictionary in Db.rules:
		if int(r.day) == int(data.day): out.append(["NEW RULE: " + String(r.title), r.text])
	var o: Dictionary = data.order
	if o.has("source"): out.append(["TODAY ONLY", "%s is burned. Shred anything with that name on it." % o.source])
	if o.has("sector"): out.append(["TODAY ONLY", "%s is being watched. Shred every %s tip, however good." % [Db.SECTOR_NAME[o.sector], String(Db.SECTOR_NAME[o.sector]).to_lower()]])
	if data.has("extra"): out.append(["", data.extra])
	return out


func _orders_height() -> int:
	var h := 0
	for l: Array in _orders_lines():
		if l[0] != "": h += Px.lines("cour10b", l[0], size.x - 18).size() * Px.height("cour10b")
		h += Px.lines("cour10", l[1], size.x - 18).size() * Px.height("cour10") + 5
	return h


func _orders() -> void:
	_sheet_of(Color("efe9da"))
	draw_rect(Rect2(0, 0, size.x, 14), Color("2a2430"))
	Px.text(self, "fix6x10", Vector2(9, 2), "FROM: THE BROKER", Color("efe9da"))
	draw_circle(Vector2(size.x - 9, 7), 3, Px.RED)
	var y := 20
	for l: Array in _orders_lines():
		if l[0] != "": y += Px.para(self, "cour10b", Vector2(9, y), l[0], size.x - 18, Px.RED if l[0] == "TODAY ONLY" else Px.INK)
		y += Px.para(self, "cour10", Vector2(9, y), l[1], size.x - 18, Px.INK) + 5


# ---------------------------------------------------------------- the book
func _book() -> void:
	draw_texture(Px.tex("prop_book"), Vector2.ZERO)
	Px.text(self, "fix4x6", Vector2(29, 17), "RULES", Color("3b2a22"), 1)


func pages() -> int:
	return ceili(_rules().size() / 6.0) if tab == "RULES" else 1


func _rules() -> Array:
	return Db.rules_on(int(data.day))


func _open_book() -> void:
	draw_rect(Rect2(-3, 2, size.x + 6, size.y + 2), Color("4a1613"))
	for s in 2:
		var r := Rect2(s * size.x / 2.0, 0, size.x / 2.0, size.y)
		draw_rect(r, Color("e6dcc0"))
		draw_texture_rect_region(Px.tex("grain"), r, Rect2(Vector2(s * 130, 0), r.size))
	for i in 9: draw_rect(Rect2(size.x / 2.0 - 9 + i, 0, 1, size.y), Color(0.25, 0.15, 0.05, 0.030 * i))
	for i in 9: draw_rect(Rect2(size.x / 2.0 + 9 - i, 0, 1, size.y), Color(0.25, 0.15, 0.05, 0.022 * i))
	var x := 8.0
	for t: String in LEFT_TABS:
		var w := Px.width("helv8b", t) + 10
		var r := Rect2(x, -10, w, 11)
		var on := t == tab
		draw_rect(r, Color("e6dcc0") if on else Color("b9a57c"))
		Px.text(self, "helv8b", Vector2(x + 5, -9), t, Px.INK if on else Color("5e4a2c"))
		fields["tab." + t] = r
		x += w + 3
	var cr := Rect2(size.x - 40, -10, 32, 11)
	draw_rect(cr, Color("7e2a22"))
	Px.text(self, "helv8b", Vector2(cr.get_center().x, -9), "SHUT", Color("f0dcc0"), 1)
	fields["tab.SHUT"] = cr
	call("_page_" + tab.to_lower())


func _page_rules() -> void:
	var rs := _rules()
	spread = clampi(spread, 0, pages() - 1)
	for i in range(spread * 6, mini(rs.size(), spread * 6 + 6)):
		var k := i - spread * 6
		var o := Vector2(9 + (k / 3) * 131, 7 + (k % 3) * 55)
		Px.text(self, "tim10b", o, "%d. %s" % [i + 1, rs[i].title], Px.RED if int(rs[i].day) == int(data.day) else Px.INK)
		Px.para(self, "helv8", o + Vector2(0, 12), rs[i].text, 116, Color("4a4048"), -1)
	if pages() > 1:
		var r := Rect2(size.x - 48, size.y - 11, 40, 10)
		Px.text(self, "helv8b", Vector2(size.x - 8, size.y - 11), "turn %d/%d >" % [spread + 1, pages()], Px.RED, 2)
		fields["tab.TURN"] = r


func _page_contacts() -> void:
	var i := 0
	Px.text(self, "tim10b", Vector2(9, 6), "Who faxes from where", Px.INK)
	for id: String in Db.informants:
		if not Game.sources.has(id): continue
		var o := Vector2(9 + (i / 5) * 131, 20 + (i % 5) * 31)
		var burned: bool = Game.order.get("source", "") == id
		Px.text(self, "fix6x10", o, id, Px.INK)
		if burned: draw_rect(Rect2(o + Vector2(-2, 5), Vector2(Px.width("fix6x10", id) + 4, 1)), Px.RED)
		Px.text(self, "fix6x10", o + Vector2(117, 0), Db.informants[id].fax, Px.RED if burned else Px.BLUE_INK, 2)
		Px.text(self, "helv8", o + Vector2(0, 10), Db.informants[id].who, Color("6b5f58"))
		i += 1


func _page_marks() -> void:
	if not Db.rule_active("UV", int(data.day)):
		Px.para(self, "tim10i", Vector2(9, 10), "This page is blank. It smells faintly of lemons.", 112, Px.FAINT)
		return
	for i in 6:
		var o := Vector2(12 + (i % 2) * 58, 8 + (i / 2) * 56)
		draw_texture_rect_region(Px.tex("watermarks"), Rect2(o, Vector2(40, 40)), Rect2(i * 40, 0, 40, 40), Color("4a3f78"))
		Px.text(self, "helv8", o + Vector2(20, 42), Db.SECTOR_NAME[Db.SECTORS[i]], Px.INK, 1)
	if Db.rule_active("STING", int(data.day)):
		Px.text(self, "tim10b", Vector2(140, 7), "If you see this one,", Px.RED)
		draw_texture_rect_region(Px.tex("watermarks"), Rect2(156, 24, 80, 80), Rect2(240, 0, 40, 40), Px.RED)
		Px.para(self, "helv8", Vector2(140, 112), "it is the Enforcement Division's own seal. Shred the lot. If you trade on it they will come for you.", 114, Px.INK, 0)


# ---------------------------------------------------------------- ultraviolet
func _draw_uv() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("2b1266"))
	draw_texture_rect_region(Px.tex("grain"), Rect2(Vector2.ZERO, size), Rect2(Vector2(_seed % 2, 0), size), Color(0.8, 0.6, 1, 1.6))
	Px.frame(self, Rect2(Vector2.ZERO, size), Color("6a3fd0"))
	if kind == "memo":
		var m: Dictionary = tip.memo
		for i in 6: draw_rect(Rect2(8, 66 + i * 10, size.x - 30 - (i * 37 % 40), 3), Color("3d1f86"))
		var cell: Array = Db.signatures[m.sig]
		draw_texture_rect_region(Px.tex("signatures"), Rect2(6, 128, 92, 26), Rect2((cell[0] + m.sigvar) * 92, cell[1] * 26, 92, 26), Color("170738"))
		if m.mark != "":
			var i := 6 if m.mark == "SEAL" else Db.SECTORS.find(m.mark)
			var glow := Color("7dffd0") if m.mark != "SEAL" else Color("ff6a5e")
			draw_texture_rect_region(Px.tex("watermarks"), Rect2(101, 127, 42, 42), Rect2(i * 40, 0, 40, 40), Color(glow, 0.3))
			draw_texture_rect_region(Px.tex("watermarks"), Rect2(102, 128, 40, 40), Rect2(i * 40, 0, 40, 40), glow)
	elif kind == "fax":
		for i in 5: draw_rect(Rect2(9, 20 + i * 22, 60 + (i * 53 % 50), 3), Color("3d1f86"))
	elif kind == "note": Px.text(self, "cour8b", Vector2(8, 40), "A.S. / 9TH FLOOR", Color("7dffd0"))
