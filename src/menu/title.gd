class_name Title
extends View
## The desk at night, seen from the chair. The menu runs on the monitor.

signal chosen(what: String)

var r := Db.rect("screen", true)
var t := 0.0
var sure := false
var items: Array = []


func _ready() -> void:
	add_child(Backdrop.of("chair_title", "night"))
	add_child(Backdrop.glass(r))
	Sfx.play("boot", 0.5)
	_build()


func _build() -> void:
	items = []
	if Game.has_save(): items.append(["continue", "CONTINUE"])
	items.append(["new", "NEW GAME"])
	items.append(["options", "OPTIONS"])
	if not OS.has_feature("web"): items.append(["quit", "QUIT"])


func tick(dt: float) -> void:
	var b := t
	t += dt
	for k: float in [0.5, 0.7, 0.9, 1.1]:
		if b < k and t >= k: Sfx.play("blip", 0.4)


func paint() -> void:
	draw_rect(r, Px.CRT_BG)
	var cx := roundf(r.get_center().x)
	var y := r.position.y + 14
	if t > 0.5:
		Px.text(self, "helv24b", Vector2(cx, y), "STOCKS,", Px.CRT, 1)
		if t > 0.7: Px.text(self, "helv24b", Vector2(cx, y + 24), "PLEASE", Px.CRT, 1)
	if t < 0.9: return
	Px.dash(self, Vector2(r.position.x + 20, y + 54), r.size.x - 40, Px.CRT_DIM)
	y += 62
	if sure:
		Px.text(self, "fix6x10", Vector2(cx, y), "START AGAIN?", Px.AMBER, 1)
		Px.text(self, "fix5x8", Vector2(cx, y + 13), "Your current desk is lost.", Px.CRT_DIM, 1)
		button("yes", Rect2(cx - 62, y + 30, 58, 15), "YES", Px.HOT, Px.CRT_BG, true, "fix6x10")
		button("no", Rect2(cx + 4, y + 30, 58, 15), "NO", Px.CRT, Px.CRT_BG, true, "fix6x10")
		return
	for i in items.size():
		var step := 15 if items.size() > 3 else 20
		var q := Rect2(cx - 62, y + i * step, 124, step - 2)
		var hot := zone(items[i][0], q)
		if hot: draw_rect(q, Px.CRT)
		Px.text(self, "fix6x10", Vector2(cx, q.position.y + floorf((q.size.y - 9) / 2.0)), items[i][1], Px.CRT_BG if hot else Px.CRT, 1)
	Px.text(self, "fix5x8", Vector2(cx, r.end.y - 14), "ENDINGS %d/7" % Opts.seen.size(), Px.CRT_DIM, 1)


func place() -> String:
	return str(sure)


func home() -> Vector2:
	return zone_center("no") if sure else super()


func back_id() -> String:
	return "no" if sure else ""


func clicked(id: String) -> void:
	Sfx.play("key1", 0.8)
	match id:
		"new":
			if Game.has_save(): sure = true
			else: chosen.emit("new")
		"yes": chosen.emit("new")
		"no": sure = false
		_: chosen.emit(id)
