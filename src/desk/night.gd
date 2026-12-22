class_name Night
extends View
## Phase four. The phone, the people who have it, the classifieds, and sleep.

signal finished

const PHONE := Vector2(44, 24)
const LCD := Rect2(214, 30, 384, 236)
const PAGE := Rect2(40, 8, 560, 312)
const CATS := [["DESK", "FOR THE DESK"], ["SOURCES", "PERSONALS"], ["MARKET", "MONEY"], ["COVER", "DISCRETION"]]

var msgs: Array = []
var at := 0
var typed := 0.0
var reply: Array = []          # lines of the answer being shown
var page := "phone"            # phone | shop
var t := 0.0
var asleep := false
var bought := {}


func _ready() -> void:
	msgs = Evening.begin_night()
	Sfx.play("buzz", 0.8)
	if msgs.is_empty(): page = "shop"


func body() -> Array:
	return reply if not reply.is_empty() else (msgs[at].text if at < msgs.size() else [])


func length() -> int:
	var n := 0
	for l: String in body(): n += l.length()
	return n


func waiting() -> bool:
	return at < msgs.size() and reply.is_empty() and msgs[at].has("choices")


func tick(dt: float) -> void:
	t += dt
	if page == "phone" and at < msgs.size() and t > 0.7:
		var b := int(typed)
		typed += dt * 62.0
		if int(typed) / 3 != b / 3 and typed < length(): Sfx.play("blip", 0.4, 0.85 if msgs[at].from == "BRANDT" else 1.0)


func pressed(id: String) -> void:
	if page == "phone" and typed < length(): typed = 9999.0
	elif id == "" and page == "phone" and not waiting(): _advance()


func _advance() -> void:
	if at >= msgs.size(): return
	reply = []
	at += 1
	typed = 0.0
	Sfx.play("phone_key")
	if at < msgs.size(): Sfx.play("buzz", 0.5)
	else: page = "shop"


func place() -> String:
	return page + str(at)


func home() -> Vector2:
	if waiting(): return Vector2(400, 150)      # nor sell anybody out
	return Vector2(320, 26) if page == "shop" else super()      # a thumb still pressing NEXT should not buy anything


func prompts() -> Array:
	if waiting(): return [["A", "CHOOSE"]] if hover != "" else [["PADY", "MAKE UP YOUR MIND"]]
	if page != "shop": return super()
	return [["A", "SLEEP" if hover == "sleep" else "BUY"]] if hover != "" else [["PAD", "LOOK AROUND"]]


func clicked(id: String) -> void:
	if asleep: return
	if id.begins_with("ans:"):
		if typed < length(): return
		reply = Evening.choose(msgs[at].id, id.substr(4))
		typed = 0.0
		Sfx.play("phone_key", 1.0, 1.2)
		if Game.ending != "":
			asleep = true
			finished.emit()
		elif reply.is_empty(): _advance()
	elif id == "next": _advance()
	elif id.begins_with("buy:"):
		if Game.buy(id.substr(4)):
			bought[id.substr(4)] = t
			Sfx.play("cash", 0.8)
			Sfx.play("scribble")
	elif id == "sleep":
		asleep = true
		Sfx.play("click")
		finished.emit()


func key(ev: InputEventKey) -> void:
	if ev.echo or not ev.keycode in [KEY_SPACE, KEY_ENTER]: return
	if page == "phone":
		if typed < length(): typed = 9999.0
		elif not waiting(): _advance()


func paint() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.01, 0.02, 0.05, 0.45))
	if page == "phone": _phone()
	else: _shop()


func _phone() -> void:
	var rise := (1.0 - pow(1.0 - clampf(t / 0.6, 0.0, 1.0), 3.0))
	var o := PHONE + Vector2(0, (1.0 - rise) * 340.0)
	var shake := Vector2(sin(t * 90.0), 0) * (1.5 if t < 0.9 else 0.0)
	draw_texture(Px.tex("phone_big"), o + shake + Vector2(6, 8), Color(0, 0, 0, 0.4))
	draw_texture(Px.tex("phone_big"), o + shake, Color(0.86, 0.9, 1.0))
	var s := Rect2(o + shake + Vector2(29, 69), Vector2(92, 80))
	draw_rect(s, Color("a9bf6e"))
	if at >= msgs.size(): return
	var m: Dictionary = msgs[at]
	Px.text(self, "fix5x8", s.position + Vector2(5, 5), "22:%02d" % (14 + at * 7), Px.LCD_INK)
	for i in 4: draw_rect(Rect2(s.end.x - 22 + i * 5, s.position.y + 11 - i * 2, 3, 3 + i * 2), Px.LCD_INK)
	Px.text(self, "helv8b", Vector2(s.get_center().x, s.position.y + 24), "FROM", Color("5c6b34"), 1)
	Px.text(self, "helv10b", Vector2(s.get_center().x, s.position.y + 35), m.from, Px.LCD_INK, 1)
	Px.text(self, "fix5x8", Vector2(s.get_center().x, s.end.y - 14), "%d OF %d" % [at + 1, msgs.size()], Color("5c6b34"), 1)
	if t < 0.7: return
	# the message, large
	var font := "fix8x13b" if false else "fix6x13"
	var ls: Array = []
	for para: String in body():
		for l in Px.lines(font, para, LCD.size.x - 36): ls.append(l)
		ls.append("")
	var bh := maxf(120.0, 34 + ls.size() * 15 + 6)
	var r := Rect2(LCD.position.x, LCD.position.y, LCD.size.x, bh)
	draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0, 0, 0, 0.45))
	draw_rect(r, Px.LCD)
	for y in range(int(r.position.y), int(r.end.y), 2): draw_rect(Rect2(r.position.x, y, r.size.x, 1), Color(0, 0, 0, 0.035))
	Px.frame(self, r, Px.LCD_INK)
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + 1, r.position.y + 60), Vector2(r.position.x + 1, r.position.y + 78), Vector2(r.position.x - 16, r.position.y + 72)]), Px.LCD)
	draw_rect(Rect2(r.position + Vector2(12, 21), Vector2(r.size.x - 24, 1)), Color(Px.LCD_INK, 0.4))
	Px.text(self, "fix6x10", r.position + Vector2(18, 8), m.from, Color("5c6b34"))
	var left := int(typed)
	var y := r.position.y + 30
	for l: String in ls:
		Px.text(self, font, Vector2(r.position.x + 18, y), l.left(maxi(0, left)), Px.LCD_INK)
		left -= l.length()
		y += 15
	y = r.end.y + 10
	if typed < length(): return
	if waiting():
		for c: Dictionary in m.choices:
			button("ans:" + c.id, Rect2(r.position.x, y, 220, 20), c.label, Px.LCD, Color("1c2412"), true, "fix6x13")
			y += 25
	else: button("next", Rect2(r.end.x - 90, y, 90, 18), "NEXT >", Px.LCD, Color("1c2412"), true, "fix6x13")


func _shop() -> void:
	Px.sheet(self, PAGE, Color("d9d5c6"), 3)
	var p := PAGE.position
	Px.text(self, "tim24b", Vector2(PAGE.get_center().x, p.y + 4), "Classified", Color("2b2730"), 1)
	Px.text(self, "fix5x7", p + Vector2(12, 18), "THE MORNING COURIER, LATE EDITION", Px.FAINT)
	Px.text(self, "fix5x7", Vector2(PAGE.end.x - 12, p.y + 18), "NO TIME WASTERS", Px.FAINT, 2)
	draw_rect(Rect2(p.x + 10, p.y + 31, PAGE.size.x - 20, 1), Px.INK)
	draw_rect(Rect2(p.x + 10, p.y + 33, PAGE.size.x - 20, 2), Px.INK)
	var cw := (PAGE.size.x - 20) / 4.0
	for i in 4:
		var x := roundf(p.x + 10 + i * cw)
		if i > 0: draw_rect(Rect2(x, p.y + 40, 1, PAGE.size.y - 50), Color(Px.INK, 0.35))
		Px.text(self, "tim12b", Vector2(x + cw / 2, p.y + 38), CATS[i][1], Px.INK, 1)
		var y := p.y + 56
		var n := 0
		for u: Dictionary in Db.upgrades:
			if u.cat != CATS[i][0]: continue
			var st := Game.can_buy(u)
			if st == "HIDDEN": continue
			_ad(u, st, Rect2(x + 5, y, cw - 10, 60))
			y += 63
			n += 1
		if n == 0: Px.para(self, "tim10i", Vector2(x + 10, y + 4), "Nothing in this column for the likes of you.", cw - 20, Px.FAINT)
	# foot
	var f := Rect2(40, 326, 560, 26)
	draw_rect(f, Color(0.02, 0.03, 0.06, 0.85))
	Px.text(self, "fix6x13", f.position + Vector2(10, 6), "CASH " + Cal.money(Game.cash), Px.AMBER)
	Px.text(self, "fix6x13", f.position + Vector2(170, 6), "HEAT %d%%" % roundi(Game.heat), Px.HOT if Game.heat >= 55 else Color("b9c4d8"))
	if Game.debt > 0: Px.text(self, "fix6x13", f.position + Vector2(260, 6), "OWED " + Cal.cash(Game.debt), Color("b9c4d8"))
	button("sleep", Rect2(f.end.x - 156, f.position.y + 3, 152, 20), "SLEEP", Px.AMBER, Color("1a1408"), true, "fix8x13b")


func _ad(u: Dictionary, st: String, r: Rect2) -> void:
	var own := st == "OWNED"
	var can := st == ""
	var hot := zone("buy:" + u.id, r, can)
	if hot: draw_rect(r, Color(0.8, 0.6, 0.1, 0.20))
	Px.frame(self, r, Color(Px.INK, 0.6 if can else 0.25))
	var ink := Px.INK if can else Px.dim(Px.INK, 0.5)
	var y := r.position.y + 3
	for l in Px.lines("helv8b", u.name, r.size.x - 8):
		Px.text(self, "helv8b", Vector2(r.position.x + 4, y), l, ink)
		y += 9
	for l in Px.lines("helv8", u.text, r.size.x - 8):
		Px.text(self, "helv8", Vector2(r.position.x + 4, y + 1), l, ink)
		y += 9
	var foot := {"": Cal.money(u.cost), "FUNDS": Cal.money(u.cost), "TRUST": "BROKER SAYS NOT YET", "OWNED": "YOURS"}[st] as String
	if st == "TRUST": Px.text(self, "fix5x7", Vector2(r.end.x - 4, r.end.y - 9), foot, Px.RED, 2)
	else: Px.text(self, "helv8b" if own else "helv10b", Vector2(r.end.x - 4, r.end.y - 14), foot, Px.RED if st == "FUNDS" else ink, 2)
	if own:
		var k := clampf((t - float(bought.get(u.id, -9.0))) / 0.4, 0.0, 1.0)
		var pts := PackedVector2Array()
		for i in int(30 * k):
			var a := -2.0 + i / 29.0 * TAU * 1.06
			pts.append(r.get_center() + Vector2(cos(a) * r.size.x * 0.49, sin(a) * r.size.y * 0.47) * (1.0 + 0.03 * sin(i * 1.9)))
		if pts.size() > 1: Px.pen(self, pts, Px.RED, 2)
