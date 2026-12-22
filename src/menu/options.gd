class_name Options
extends View
## Options, and the pause screen when a run is going.

signal closed
signal abandon

const BOX := Rect2(180, 48, 280, 264)
var in_game := false
var sure := false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func paint() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.62))
	draw_rect(BOX, Px.CRT_BG)
	Px.frame(self, BOX, Px.CRT)
	Px.text(self, "fix8x13b", Vector2(320, BOX.position.y + 10), "PAUSED" if in_game else "OPTIONS", Px.CRT, 1)
	var y := BOX.position.y + 34
	_slider("sound", y, "SOUND", Opts.sound)
	_slider("music", y + 20, "MUSIC", Opts.music)
	_choice("clock", y + 44, "MORNING CLOCK", Opts.clock, {"OFF": "Look for as long as you like.", "RELAXED": "Time passes slowly.", "STANDARD": "A brisk morning.", "STRICT": "The bell does not wait."}[Opts.clock])
	_choice("hints", y + 74, "BROKER'S ADVICE", "ON" if Opts.hints else "OFF", "")
	_choice("calm", y + 94, "CALM MODE", "ON" if Opts.calm else "OFF", "No flashing, no shaking.")
	_choice("full", y + 124, "FULL SCREEN", "SWITCH" if OS.has_feature("web") else ("ON" if Opts.fullscreen else "OFF"), "")
	var b := BOX.end.y - 28
	if in_game:
		button("back", Rect2(BOX.position.x + 14, b, 120, 17), "BACK TO WORK", Px.AMBER, Px.CRT_BG, true, "fix6x10")
		button("quit", Rect2(BOX.end.x - 134, b, 120, 17), "LOSE TODAY, QUIT" if sure else "LEAVE", Px.HOT, Px.CRT_BG, true, "fix6x10")
	else: button("back", Rect2(260, b, 120, 17), "BACK", Px.AMBER, Px.CRT_BG, true, "fix6x10")


func _slider(id: String, y: float, label: String, v: float) -> void:
	Px.text(self, "fix6x10", Vector2(BOX.position.x + 14, y), label, Px.CRT)
	var s := Rect2(BOX.position.x + 134, y, 130, 9)
	zone(id, s.grow(4))
	if down == id and not Opts.pad:
		v = clampf(snappedf((mouse.x - s.position.x) / s.size.x, 0.05), 0.0, 1.0)
		if v != float(Opts.get(id)):
			Opts.set(id, v)
			Sfx.play("notch", 0.5)
	Px.frame(self, s, Px.CRT_DIM)
	draw_rect(Rect2(s.position + Vector2(1, 1), Vector2((s.size.x - 2) * v, 7)), Px.CRT)


func _choice(id: String, y: float, label: String, v: String, note: String) -> void:
	Px.text(self, "fix6x10", Vector2(BOX.position.x + 14, y), label, Px.CRT)
	button(id, Rect2(BOX.position.x + 134, y - 2, 130, 14), v, Px.CRT, Px.CRT_BG, true, "fix6x10")
	if note != "": Px.text(self, "fix5x8", Vector2(BOX.position.x + 14, y + 14), note, Px.CRT_DIM)


func home() -> Vector2:
	return zone_center("back")


func back_id() -> String:
	return "back"


func nudge(d: Vector2) -> bool:
	if not hover in ["sound", "music"] or d.x == 0.0: return false
	Opts.set(hover, clampf(snappedf(float(Opts.get(hover)) + d.x * 0.05, 0.05), 0.0, 1.0))
	Opts.store()
	Sfx.play("notch", 0.5)
	return true


func prompts() -> Array:
	return [["PADX", "LOUDER, SOFTER"], ["B", "BACK"]] if hover in ["sound", "music"] else super()


func released(id: String) -> void:
	if id in ["sound", "music"]: Opts.store()


func clicked(id: String) -> void:
	Sfx.play("click", 0.7)
	match id:
		"clock": Opts.clock = Opts.CLOCKS[(Opts.CLOCKS.find(Opts.clock) + 1) % 4]
		"hints": Opts.hints = not Opts.hints
		"calm": Opts.calm = not Opts.calm
		"full":
			if OS.has_feature("web"): JavaScriptBridge.eval("window.fullSwitch && window.fullSwitch()")
			else: Opts.fullscreen = not Opts.fullscreen
		"back": closed.emit()
		"quit":
			if sure: abandon.emit()
			sure = true
			return
	Opts.store()
