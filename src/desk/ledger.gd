class_name Ledger
extends View
## Phase three. What was true, who noticed, what it costs, and how much of the rest goes to Brandt.

signal finished

const L := Rect2(70, 14, 246, 332)
const R := Rect2(326, 14, 246, 332)
const SHARES := [0.0, 0.1, 0.25, 0.5, 1.0]

var paid := {}                # bribe index -> true
var share := 0.0
var shown := 0.0
var heat_before := 0.0
var signed := 0.0             # seconds since the pen came down; 0 = not yet
var slide := 0.0
var _rows := 0
var _tick := 0
var tips: Array = []
var heats: Array = []


func _ready() -> void:
	for r: Dictionary in Game.report: (tips if r.k == "tip" else heats).append(r)
	var gained := 0.0
	for h: Dictionary in heats: gained += h.v
	heat_before = clampf(Game.heat - gained, 0.0, 100.0)
	for i in Game.bribes.size(): paid[i] = true
	Sfx.play("printer", 0.7)


func bribe_total() -> float:
	var s := 0.0
	for i: int in paid:
		if paid[i]: s += Game.bribes[i].amount
	return s


func after_bills() -> float:
	return Game.cash - Game.fees_total() - bribe_total()


func repay() -> float:
	return clampf(floorf(maxf(0.0, after_bills()) * share), 0.0, Game.debt)


func tick(dt: float) -> void:
	slide = minf(1.0, slide + dt * 2.2)
	if slide >= 1.0: shown += dt * 9.0
	if int(shown) != _tick and shown < _rows + 1:
		_tick = int(shown)
		Sfx.play("blip_low", 0.35)
	if signed > 0.0:
		var b := signed
		signed += dt
		if b < 0.7 and signed >= 0.7:
			Sfx.play("stamp")
			Fx.impact(0.4)
		if b < 1.8 and signed >= 1.8:
			var idx: Array = []
			for i: int in paid:
				if paid[i]: idx.append(i)
			Game.settle_ledger(idx, repay())
			finished.emit()


func pressed(id: String) -> void:
	if id == "" or shown < _rows:
		if shown < _rows: down = ""      # that press was only to hurry the tallying along
		shown = 99.0


func home() -> Vector2:
	if shown < _rows: return AWAY
	var now := zone_center("sh:%.2f" % share)      # never on the signature: a thumb in a hurry would sign
	return now if now.x >= 0.0 else zone_center("sign")


func targets() -> Array:
	return super() if shown >= _rows else []


func clicked(id: String) -> void:
	if signed > 0.0: return
	if id.begins_with("bribe:"):
		var i := int(id.substr(6))
		paid[i] = not paid[i]
		Sfx.play("scribble", 0.7)
	elif id.begins_with("sh:"):
		share = float(id.substr(3))
		Sfx.play("scribble", 0.5, 1.2)
	elif id == "sign" and shown >= _rows:
		signed = 0.001
		active = false
		Sfx.play("scribble")


func key(ev: InputEventKey) -> void:
	if ev.keycode in [KEY_SPACE, KEY_ENTER] and not ev.echo:
		if shown < _rows: shown = 99.0
		else: clicked("sign")


func paint() -> void:
	var e := 1.0 - pow(1.0 - slide, 3.0)
	_rows = 0
	_report(Vector2(0, (1.0 - e) * 380.0))
	_invoice(Vector2(0, (1.0 - e) * 460.0))


func _row() -> bool:
	_rows += 1
	return shown >= _rows


func _head(p: Vector2, title: String, sub: String, w: float) -> void:
	Px.text(self, "tim14b", p + Vector2(12, 8), title)
	Px.text(self, "fix5x7", p + Vector2(w - 12, 15), sub, Px.FAINT, 2)
	draw_rect(Rect2(p + Vector2(12, 26), Vector2(w - 24, 1)), Px.INK)
	draw_rect(Rect2(p + Vector2(12, 28), Vector2(w - 24, 1)), Px.INK)


func _report(o: Vector2) -> void:
	var p := L.position + o
	Px.sheet(self, Rect2(p, L.size), Px.PAPER, 1)
	_head(p, "What was true", Cal.full(Game.day), L.size.x)
	var y := p.y + 35
	var x := p.x + 12
	var w := L.size.x - 24
	if tips.is_empty():
		if _row(): Px.text(self, "tim10i", Vector2(x, y), "No tips were in play today.", Px.FAINT)
		y += 14
	for t: Dictionary in tips:
		var ok := _row()
		var ls := Px.lines("tim10", t.t, w - 16)
		if ok:
			var c := Px.GREEN if t.v > 0 else (Px.RED if t.v < 0 else Px.FAINT)
			if t.v > 0:
				Px.pen(self, PackedVector2Array([Vector2(x, y + 6), Vector2(x + 3, y + 9), Vector2(x + 9, y + 2)]), c, 2)
			elif t.v < 0:
				Px.pen(self, PackedVector2Array([Vector2(x, y + 2), Vector2(x + 7, y + 9)]), c, 2)
				Px.pen(self, PackedVector2Array([Vector2(x + 7, y + 2), Vector2(x, y + 9)]), c, 2)
			else: draw_rect(Rect2(x + 1, y + 6, 7, 1), c)
			for i in ls.size(): Px.text(self, "tim10", Vector2(x + 16, y + i * 11), ls[i], Px.INK if t.v != 0 else Px.FAINT)
		y += ls.size() * 11 + 4
	# -- heat
	y = maxf(y + 4, p.y + 150)
	Px.text(self, "tim12b", Vector2(x, y), "Who noticed")
	draw_rect(Rect2(x, y + 15, w, 1), Px.INK)
	y += 19
	if heats.is_empty():
		if _row(): Px.text(self, "tim10i", Vector2(x, y), "Nobody. You did nothing worth noticing.", Px.FAINT)
		y += 13
	for h: Dictionary in heats:
		var ok := _row()
		var ls := Px.lines("tim10", h.t, w - 36)
		if ok:
			for i in ls.size(): Px.text(self, "tim10", Vector2(x, y + i * 11), ls[i])
			Px.text(self, "helv10b", Vector2(x + w, y), "%+.1f" % h.v, Px.RED if h.v > 0 else Px.GREEN, 2)
		y += ls.size() * 11 + 2
	# gauge
	var full := shown >= _rows
	var gy := p.y + L.size.y - 52
	var cur := lerpf(heat_before, clampf(Game.heat, 0, 100), clampf((shown - _rows) / 6.0, 0.0, 1.0))
	Px.text(self, "fix5x7", Vector2(x, gy - 9), "HEAT", Px.FAINT)
	Px.text(self, "helv10b", Vector2(x + w, gy - 13), "%s  %d%%" % [Heat.band(cur), roundi(cur)], Px.RED if cur >= Heat.AUDIT else Px.INK, 2)
	var g := Rect2(x, gy, w, 9)
	draw_rect(g, Color(0, 0, 0, 0.10))
	draw_rect(Rect2(g.position, Vector2(w * cur / 100.0, 9)), Px.GREEN if cur < 30 else (Color("c98a1e") if cur < 55 else Px.RED))
	Px.frame(self, g, Px.INK)
	for m: Array in [[Heat.LETTER, "LETTER"], [Heat.AUDIT, "AUDIT"], [Heat.WATCHED, "WATCHED"], [Heat.RAID, "RAID"]]:
		var mx := roundf(x + w * m[0] / 100.0)
		draw_rect(Rect2(mx - (1 if m[0] == 100.0 else 0), gy - 2, 1, 13), Px.INK)
		Px.text(self, "fix5x7", Vector2(mx, gy + 14), m[1], Px.INK if cur < m[0] else Px.RED, 2 if m[0] == 100.0 else 1)
	if full:
		var cool := Heat.nightly(Game.last_insider_day == Game.day, "vanya" in Game.owned)
		Px.text(self, "tim10i", Vector2(x, gy + 26), "It cools by %.0f overnight%s." % [cool, "" if cool >= 7.0 else ". More on a day without tips"], Px.FAINT)


func _line(x: float, y: float, w: float, label: String, amount: float, strike := false, col := Px.INK) -> void:
	var a := Px.text(self, "tim10", Vector2(x, y), label, Px.FAINT if strike else col)
	var s := Cal.money(amount)
	var b := Px.width("fix6x10", s)
	Px.text(self, "fix6x10", Vector2(x + w, y + 1), s, Px.FAINT if strike else col, 2)
	Px.dash(self, Vector2(x + a + 4, y + 9), w - a - b - 8, Px.dim(Px.FAINT, 0.7), 1, 2)


func _invoice(o: Vector2) -> void:
	var p := R.position + o
	Px.sheet(self, Rect2(p, R.size), Color("e6e3d4"), 5)
	_head(p, "What it costs", "DAY %d" % Game.day, R.size.x)
	var y := p.y + 35
	var x := p.x + 12
	var w := R.size.x - 24
	if _row(): _line(x, y, w, "Cash at the close", Game.cash)
	y += 15
	for f: Dictionary in Game.fees():
		if _row(): _line(x, y, w, f.t, -f.v)
		y += 13
	if not Game.bribes.is_empty():
		y += 3
		Px.text(self, "fix5x7", Vector2(x, y), "THEIR CUT. %s TO CROSS A NAME OUT." % Opts.tap().to_upper(), Px.FAINT)
		y += 9
		for i in Game.bribes.size():
			var b: Dictionary = Game.bribes[i]
			if _row():
				var r := Rect2(x - 3, y - 1, w + 6, 13)
				if zone("bribe:%d" % i, r, signed == 0.0): draw_rect(r, Color(0, 0, 0, 0.07))
				_line(x, y, w, b.source, -b.amount, not paid[i])
				if not paid[i]:
					Px.pen(self, PackedVector2Array([Vector2(x - 2, y + 7), Vector2(x + w, y + 4)]), Px.RED)
					Px.text(self, "fix5x7", Vector2(x + 70, y + 4), "WILL TALK", Px.RED)
			y += 13
	y += 3
	draw_rect(Rect2(x, y, w, 1), Px.INK)
	var left := after_bills()
	if _row():
		Px.text(self, "tim10b", Vector2(x, y + 4), "Left over")
		Px.text(self, "fix6x13b", Vector2(x + w, y + 4), Cal.money(left), Px.INK if left >= 0.0 else Px.RED, 2)
	y += 22
	# -- Brandt
	if Game.debt > 0.0:
		var by := maxf(y + 2, p.y + 168)
		draw_rect(Rect2(x - 4, by, w + 8, 78), Color(0.75, 0.62, 0.2, 0.16))
		Px.text(self, "tim12b", Vector2(x, by + 4), "To Mr Brandt")
		Px.text(self, "tim10", Vector2(x + w, by + 6), "due %s" % Cal.short(Game.deadline), Px.RED if Game.deadline - Game.day <= 5 else Px.FAINT, 2)
		for i in SHARES.size():
			var r := Rect2(x + i * 45, by + 21, 42, 18)
			var on := is_equal_approx(share, SHARES[i])
			var hot := zone("sh:%.2f" % SHARES[i], r, signed == 0.0)
			draw_rect(r, Px.INK if on else (Color(0, 0, 0, 0.12) if hot else Color(1, 1, 1, 0.35)))
			Px.frame(self, r, Px.INK)
			Px.text(self, "fix5x8", r.position + Vector2(21, 5), ["NONE", "10%", "25%", "50%", "ALL"][i], Px.PAPER if on else Px.INK, 1)
		_line(x, by + 42, w, "Pay tonight", repay())
		_line(x, by + 56, w, "Still owed", Game.debt - repay(), false, Px.RED)
		y = by + 82
	# -- signature
	var keep := left - repay()
	var by2 := p.y + R.size.y - 70
	if shown >= _rows:
		Px.text(self, "tim10b", Vector2(x, by2), "You keep")
		Px.text(self, "tim18b", Vector2(x + w, by2 - 5), Cal.money(keep), Px.INK if keep >= 0.0 else Px.RED, 2)
		if keep >= 0.0 and keep < Game.RENT + Game.DATA_FEE and Game.debt > 0.0:
			Px.text(self, "tim10i", Vector2(x, by2 + 12), "Rent and data are %s tomorrow, too." % Cal.money(Game.RENT + Game.DATA_FEE), Px.RED)
		elif Game.path == "syndicate" and keep < Game.PDT_FLOOR and left >= Game.PDT_FLOOR: Px.text(self, "tim10i", Vector2(x, by2 + 12), "Under $25,000 you get three public trades a week.", Px.FAINT)
		elif left < 0.0: Px.text(self, "tim10i", Vector2(x, by2 + 12), "This will not clear. There is no second chance.", Px.RED)
		var sr := Rect2(x, by2 + 27, w, 34)
		var hot := zone("sign", sr, signed == 0.0)
		draw_rect(sr, Color(0, 0, 0, 0.08) if hot else Color(1, 1, 1, 0.25))
		Px.dash(self, Vector2(x + 8, by2 + 52), w - 16, Px.INK, 3, 2)
		Px.text(self, "helv10b", Vector2(x + 8, by2 + 38), "X", Px.RED)
		if signed == 0.0:
			var a := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 260.0)
			Px.text(self, "tim10i", Vector2(x + w / 2, by2 + 38), "sign here", Color(Px.INK, 1.0 if hot else a), 1)
		else: _sign(Vector2(x + 26, by2 + 48), clampf(signed / 0.55, 0.0, 1.0))
		if signed > 0.7:
			draw_set_transform(p + Vector2(150, 196), -0.21)
			var c := Color(Px.RED, 0.86)
			for k in 2: Px.frame(self, Rect2(-46 + k * 2, -16 + k * 2, 92 - k * 4, 32 - k * 4), c)
			Px.text(self, "helv24b", Vector2(0, -13), "PAID" if keep >= 0.0 else "VOID", c, 1)
			draw_set_transform(Vector2.ZERO)


func _sign(o: Vector2, k: float) -> void:
	var pts := PackedVector2Array()
	var n := int(70 * k)
	for i in n:
		var t := i / 69.0
		pts.append(o + Vector2(t * 128.0 + sin(t * 34.0) * 5.0, -8.0 * sin(t * 27.0) * (1.0 - t * 0.7) - 4.0 * sin(t * 9.0)))
	if pts.size() > 1: Px.pen(self, pts, Px.BLUE_INK)
