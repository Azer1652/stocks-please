class_name Ending
extends View
## Seven ways out. Picture, a few lines, then the case file.

signal done(what: String)

const ALL := {
	"scapegoat": {"name": "The Scapegoat", "art": "chair_raid", "city": "night", "stamp": "CONVICTED", "bed": "",
		"text": ["They come at ten past four, because people are softer at ten past four.", "You ring the number. It is not in service. It never was.", "Twenty years, federal. Brandt testifies against you in a very good suit."]},
	"margin": {"name": "Margin Called", "art": "chair_dark", "city": "night", "stamp": "BANKRUPT", "bed": "",
		"text": ["FUNDS INSUFFICIENT.", "The power goes at midnight. They are polite about it.", "Nobody came for you. Nobody had to. The market did it on its own."]},
	"terminated": {"name": "Terminated", "art": "end_box", "city": "", "stamp": "DISMISSED", "bed": "",
		"text": ["The box was packed before you got there.", "The guard walks you down. He used to say good morning.", "On the ninth floor, someone is already adjusting your chair."]},
	"whistleblower": {"name": "The Whistleblower", "art": "end_cubicle", "city": "", "stamp": "COOPERATED", "bed": "",
		"text": ["You wore the wire for eleven days. The Broker never once raised their voice.", "They arrested someone. You were not told who.", "County Records, cubicle 40, $5.15 an hour. You still check the figures. They always add up."]},
	"kingpin": {"name": "The Kingpin", "art": "end_beach", "city": "", "stamp": "AT LARGE", "bed": "waves",
		"text": ["The money leaves in fifty pieces and lands as one.", "The hard drive takes four swings. It is tougher than most people you have met.", "No treaty here, and no rain. Every morning you look for the catch. You have not found it yet."]},
	"clean": {"name": "Clean Hands", "art": "end_sunrise", "city": "", "stamp": "NO CASE", "bed": "mus_dawn",
		"text": ["Four hundred thousand dollars, one honest trade at a time.", "The phone was still on the mat. You drop it in a glass of water. It rings once.", "The same grey city. You slept."]},
	"quiet": {"name": "The Quiet Exit", "art": "chair_morning", "city": "morning", "stamp": "CASE CLOSED", "bed": "mus_dawn",
		"text": ["Three mornings running the fax printed, and you let it.", "Doyle closes a folder with nothing new in it. You owe nobody anything.", "You turn the lamp off yourself. That was the winning move. It was always the winning move."]},
}

var id := "scapegoat"
var t := 0.0
var typed := 0.0
var back: Backdrop
var page := 0
var _siren := 0.0
var _screen := Db.rect("screen", true)


func _ready() -> void:
	var e: Dictionary = ALL[id]
	back = Backdrop.of(e.art, e.city)
	add_child(back)
	move_child(back, 0)
	if e.art == "chair_raid":
		var dark := Sprite2D.new()
		dark.centered = false
		dark.texture = Px.tex("chair_dark")
		back.add_child(dark)
		dark.name = "Dark"
	Opts.saw(id)
	if e.bed != "": Sfx.bed(e.bed, 0.9)
	match id:
		"scapegoat": Sfx.play("siren", 0.8)
		"margin": Sfx.play("powerdown")
		"terminated": Sfx.play("thunder", 0.6)


func body() -> Array:
	return ALL[id].text


func length() -> int:
	var n := 0
	for l: String in body(): n += l.length()
	return n


func tick(dt: float) -> void:
	t += dt
	if t > 1.6 and page == 0:
		var b := int(typed)
		typed += dt * 34.0
		if int(typed) / 3 != b / 3 and typed < length(): Sfx.play("blip_low", 0.25)
	if id == "scapegoat":
		var on := fmod(t, 1.1) < 0.55
		back.get_node("Dark").modulate.a = 0.35 if Opts.calm else (0.0 if on else 0.75)
		_siren -= dt
		if _siren <= 0.0 and t < 14.0:
			_siren = 3.4
			Sfx.play("siren", 0.5)


func paint() -> void:
	if ALL[id].art.begins_with("chair"):
		draw_rect(_screen, Color("020504"))
		if id == "margin" and fmod(t, 1.2) < 0.8 and t < 7.0:
			Px.text(self, "fix6x13", _screen.get_center() + Vector2(0, -14), "FUNDS", Px.HOT, 1)
			Px.text(self, "fix6x13", _screen.get_center(), "INSUFFICIENT", Px.HOT, 1)
	if page == 0: _story()
	else: _file()


func _story() -> void:
	if t < 1.2: return
	var a := clampf((t - 1.2) / 0.8, 0.0, 1.0)
	for i in 85: draw_rect(Rect2(0, 190 + i * 2, 640, 2), Color(0, 0, 0, 0.86 * a * smoothstep(0.0, 32.0, i)))
	Px.text(self, "tim24b", Vector2(60, 240), ALL[id].name, Color(1, 0.94, 0.8, a))
	var y := 272.0
	var left := int(typed)
	for l: String in body():
		for q in Px.lines("fix6x10", l, 520):
			Px.text(self, "fix6x10", Vector2(60, y), q.left(maxi(0, left)), Color("d5d9e6"))
			left -= q.length()
			y += 12
		y += 4
	if typed >= length(): button("file", Rect2(500, 238, 84, 17), "CASE FILE", Px.AMBER, Color("120d04"), true, "fix6x10")


func _file() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.5))
	var r := Rect2(170, 14, 300, 332)
	Px.box(self, Rect2(r.position + Vector2(-8, -4), r.size + Vector2(16, 10)), Color("b08d4f"), Color("7d6130"))
	Px.sheet(self, r, Px.PAPER, 4)
	var p := r.position + Vector2(18, 14)
	Px.text(self, "cour14b", p, "CASE FILE 99-1042")
	Px.text(self, "fix5x7", Vector2(r.end.x - 16, p.y + 4), "ENFORCEMENT DIVISION", Px.FAINT, 2)
	draw_rect(Rect2(p + Vector2(0, 20), Vector2(264, 1)), Px.INK)
	var s := Game.stats
	var rows := [["Outcome", ALL[id].name], ["Last day", "%s (day %d)" % [Cal.short(maxi(1, Game.day)), Game.day]], ["Cash", Cal.money(Game.cash)], ["Still owed", Cal.money(Game.debt)],
		["Made at market", Cal.money(s.earned)], ["Best trade", Cal.money(s.best)], ["Worst trade", Cal.money(s.worst)], ["Trades, on tips / public", "%d / %d" % [Game.insider_trades, s.public]]]
	if Game.path == "syndicate" or s.tips > 0:
		rows.append_array([["Forgeries proven", str(int(s.caught))], ["Forgeries believed", str(int(s.fooled))], ["Good tips shredded", str(int(s.burned_good))], ["Traps avoided", str(int(s.dodged))], ["Bribes paid", Cal.money(s.bribes)], ["Sources cheated", str(int(s.stiffed))]])
	rows.append(["Heat at the end", "%d%%" % roundi(Game.heat)])
	var y := p.y + 28
	for q: Array in rows:
		var a := Px.text(self, "cour10", Vector2(p.x, y), q[0], Color("5b5468"))
		var b := Px.text(self, "cour10b", Vector2(r.end.x - 18, y), q[1], Px.INK, 2)
		Px.dash(self, Vector2(p.x + a + 4, y + 9), 264 - a - b - 8, Px.dim(Px.FAINT, 0.6), 1, 2)
		y += 14
	draw_set_transform(Vector2(400, 292), -0.2)
	var w := Px.width("helv14b", ALL[id].stamp) + 20.0
	for k in 2: Px.frame(self, Rect2(-w / 2 + k * 2, -13 + k * 2, w - k * 4, 26 - k * 4), Color(Px.RED, 0.85))
	Px.text(self, "helv14b", Vector2(0, -8), ALL[id].stamp, Color(Px.RED, 0.85), 1)
	draw_set_transform(Vector2.ZERO)
	button("again", Rect2(p.x, r.end.y - 28, 90, 17), "NEW GAME", Px.INK, Px.PAPER, true, "fix6x10")
	button("title", Rect2(p.x + 96, r.end.y - 28, 60, 17), "TITLE", Px.INK, Px.PAPER, true, "fix6x10")


func pressed(z: String) -> void:
	if z == "" and page == 0 and t > 1.6: typed = 9999.0


func place() -> String:
	return str(page)


func clicked(z: String) -> void:
	match z:
		"file":
			page = 1
			Sfx.play("paper_drop")
			Sfx.play("stamp", 0.7)
		"again": done.emit("new")
		"title": done.emit("title")
