class_name Intro
extends View
## How you came to owe two million dollars, and who offered to help.

signal done(path: String)

const LETTER := "The bank has a word for what you did on Friday, and it has decided not to use it yet.\n\nYou owe us two million dollars. You have thirty trading days. Your old desk has been moved somewhere private. It has a terminal, a fax machine and a window.\n\nI do not care where the money comes from. I would like to be able to say I never asked."

var room: Room
var step := 0
var t := 0.0
var curve := PackedFloat32Array()
var presses := 0
var rng := RandomNumberGenerator.new()
var typed := 0.0
var _beat := 0.0


func _ready() -> void:
	rng.seed = 11
	room.visible = false
	curve.append(0.0)
	Sfx.play("news", 0.6)


func loss() -> float:
	# drifts, then falls through the floor
	var k := clampf(t / 9.0, 0.0, 1.0)
	return 41_000.0 * (1.0 - k) - 2_000_000.0 * pow(k, 2.6)


func tick(dt: float) -> void:
	t += dt
	match step:
		0:
			Fx.crt = 1.0
			while curve.size() < int(minf(t, 9.0) * 34.0): curve.append(loss() + rng.randfn(0.0, 16000.0 + absf(loss()) * 0.03))
			_beat -= dt
			if _beat <= 0.0 and t < 9.0:
				_beat = lerpf(0.55, 0.09, clampf(t / 9.0, 0, 1))
				Sfx.play("tick_down", 0.5, lerpf(1.2, 0.55, t / 9.0))
			Fx.mood(-clampf((t - 2.0) / 7.0, 0.0, 0.8))
			if t > 9.0 and t - dt <= 9.0:
				Sfx.play("powerdown")
				Fx.impact(1.5)
				Sfx.play("lose")
			if t > 12.5: _go(1)
		1, 2:
			typed += dt * (58.0 if step == 1 else 40.0)


func _go(s: int) -> void:
	step = s
	t = 0.0
	typed = 0.0
	Fx.crt = 0.0
	Fx.mood(0.0)
	room.visible = true
	room.clock = 1080 if s == 1 else 1390
	room.set_state("dusk" if s == 1 else "night", true)
	if s == 1: Sfx.play("paper_drop")
	else: Sfx.play("buzz")


func paint() -> void:
	match step:
		0: _crash()
		1: _letter()
		2: _door()


func _crash() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Px.CRT_BG)
	Px.text(self, "fix6x10", Vector2(24, 16), "FRIDAY 1 OCTOBER 1999", Px.CRT_DIM)
	Px.text(self, "fix6x10", Vector2(616, 16), "CARROW & BOYLE   DESK 14", Px.CRT_DIM, 2)
	if t > 9.3:
		if t > 10.0: Px.text(self, "fix8x13b", Vector2(320, 150), "That was not your money.", Px.CRT, 1)
		return
	var box := Rect2(24, 34, 592, 210)
	Px.frame(self, box, Px.CRT_DARK)
	var lo := minf(-120000.0, loss() * 1.12)
	var hi := 140000.0
	var y0 := roundf(remap(0.0, lo, hi, box.end.y - 6, box.position.y + 6))
	Px.dash(self, Vector2(box.position.x, y0), box.size.x, Px.CRT_DIM)
	var prev := Vector2.ZERO
	for i in curve.size():
		var q := Vector2(box.position.x + 4 + i * 1.9, clampf(remap(curve[i], lo, hi, box.end.y - 6, box.position.y + 6), box.position.y + 2, box.end.y - 2))
		if i > 0:
			var c := Px.CRT if curve[i] > 0.0 else Px.HOT
			draw_line(prev, q, Px.dim(c, 0.25), 4.0)
			draw_line(prev, q, c, 1.0)
		prev = q
	var v := loss()
	Px.text(self, "fix6x10", Vector2(24, 256), "SHORT TULIP FUTURES", Px.CRT)
	Px.text(self, "helv24b", Vector2(24, 272), ("+" if v > 0 else "") + Cal.money(v), Px.CRT if v > 0 else Px.HOT)
	var k := Rect2(470, 262, 132, 44)
	var hot := zone("close", k)
	draw_texture(Px.tex("key_down" if down == "close" and hot else "key_up"), k.position)
	Px.text(self, "fix8x13b", k.position + Vector2(66, 17 if down == "close" and hot else 15), "CLOSE IT", Color("ffe9d8"), 1)
	if presses > 0: Px.text(self, "fix6x13", Vector2(320, 322), ["NO BUYERS", "NO BUYERS", "ORDER REJECTED", "NO BUYERS AT ANY PRICE", "PLEASE STOP PRESSING THAT"][mini(presses - 1, 4)], Px.HOT, 1)
	elif v < -90000.0 and fmod(t, 0.6) < 0.35: Px.text(self, "fix6x13", Vector2(320, 322), "GET OUT", Px.HOT, 1)


func _letter() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.35))
	var e := 1.0 - pow(1.0 - clampf(t / 0.6, 0.0, 1.0), 3.0)
	var r := Rect2(185, 40 + (1.0 - e) * 360.0, 270, 268)
	Px.sheet(self, r, Px.PAPER, 2)
	var p := r.position + Vector2(20, 16)
	Px.text(self, "tim18b", p, "Carrow & Boyle")
	Px.text(self, "helv8", p + Vector2(0, 21), "Private Bankers. Est. 1871", Px.FAINT)
	draw_rect(Rect2(p + Vector2(0, 33), Vector2(230, 1)), Px.INK)
	Px.text(self, "tim10", p + Vector2(0, 40), "By hand. Sunday 3 October 1999", Px.FAINT)
	var y := p.y + 60
	var left := int(typed)
	for l in Px.lines("tim12b" if false else "tim10", LETTER, 230):
		Px.text(self, "tim10", Vector2(p.x, y), l.left(maxi(0, left)))
		left -= l.length()
		y += 12 if l != "" else 7
	if typed < LETTER.length(): return
	_scrawl(Vector2(p.x + 4, y + 18))
	Px.text(self, "tim10b", Vector2(p.x, y + 32), "Marcus Brandt")
	button("next", Rect2(r.end.x - 96, r.end.y - 28, 80, 16), "UNDERSTOOD", Px.INK, Px.PAPER, true, "fix6x10")


func _scrawl(o: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 60:
		var u := i / 59.0
		pts.append(o + Vector2(u * 82.0, -11.0 * sin(u * 21.0) * pow(1.0 - u, 0.8) + 2.0 * sin(u * 60.0)))
	Px.pen(self, pts, Px.BLUE_INK)


func _door() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.45))
	var e := 1.0 - pow(1.0 - clampf(t / 0.7, 0.0, 1.0), 3.0)
	var o := Vector2(70, 20 + (1.0 - e) * 360.0) + Vector2(sin(t * 90.0) * (1.5 if fmod(t, 2.4) < 0.7 and typed < 200 else 0.0), 0)
	draw_texture(Px.tex("phone_big"), o + Vector2(6, 8), Color(0, 0, 0, 0.4))
	draw_texture(Px.tex("phone_big"), o, Color(0.86, 0.9, 1.0))
	var s := Rect2(o + Vector2(29, 69), Vector2(92, 80))
	draw_rect(s, Color("a9bf6e"))
	Px.text(self, "helv8b", Vector2(s.get_center().x, s.position.y + 20), "NUMBER", Px.LCD_INK, 1)
	Px.text(self, "helv8b", Vector2(s.get_center().x, s.position.y + 32), "WITHHELD", Px.LCD_INK, 1)
	var lines := ["Someone has pushed a telephone under your door.", "It is ringing.", "", "You can pick it up.", "Or you can leave it on the mat, go to Brandt in the morning, tell the truth, and pay back what you can by trading like everyone else."]
	var y := 70.0
	var left := int(typed)
	for l: String in lines:
		for q in Px.lines("fix6x13", l, 320):
			Px.text(self, "fix6x13", Vector2(256, y), q.left(maxi(0, left)), Color("d9dfee"))
			left -= q.length()
			y += 16
	if left < 0: return
	y += 14
	button("syndicate", Rect2(256, y, 250, 22), "PICK IT UP", Px.LCD, Color("1c2412"), true, "fix8x13b")
	button("straight", Rect2(256, y + 28, 250, 22), "LEAVE IT ON THE MAT", Color("b9c4d8"), Color("141a26"), true, "fix6x13")
	Px.text(self, "fix5x8", Vector2(256, y + 58), "The second is the hard way. Best after a first game.", Color("7f8aa3"))


func pressed(id: String) -> void:
	if id == "close":
		presses += 1
		Sfx.play("bigkey", 0.7)
		Sfx.play("beep_err", 0.6)
	elif id == "" and step > 0: typed = 9999.0
	elif id == "" and step == 0 and t > 9.6: _go(1)


func place() -> String:
	return str(step)


func clicked(id: String) -> void:
	match id:
		"next": _go(2)
		"syndicate", "straight":
			Sfx.play("phone_key" if id == "syndicate" else "drawer")
			active = false
			done.emit(id)


func key(ev: InputEventKey) -> void:
	if ev.keycode in [KEY_SPACE, KEY_ENTER] and not ev.echo:
		if step == 0: _go(1)
		elif typed < 400.0: typed = 9999.0
		elif step == 1: _go(2)
