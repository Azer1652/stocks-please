extends Node
## Owns the 640x360 picture, the post effects, the cursor and the order in which a day happens.

var port: SubViewport
var post: ShaderMaterial
var room: Room
var stage: Node2D               # the view currently running
var layer: Node2D
var card: Node2D
var menu: Options
var pause_key: PauseKey
var pad: Pad
var bar: Node2D                 # the gamepad's prompts
var phase := ""
var _fade := 1.0
var _fade_to := 0.0
var _fade_speed := 2.0
var _heat := 0.0
var _crt := 0.0
var _card := ["", "", ""]
var _card_t := 99.0
var _cursor := ""
var _by_pad := false
var _busy := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	randomize()
	var box := SubViewportContainer.new()
	box.stretch = true
	box.stretch_shrink = 3
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	post = ShaderMaterial.new()
	post.shader = load("res://src/fx/post.gdshader")
	box.material = post
	box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR      # the shader does its own snapping
	add_child(box)
	port = SubViewport.new()
	port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	port.snap_2d_transforms_to_pixel = true
	port.snap_2d_vertices_to_pixel = true
	box.add_child(port)
	room = Room.new()
	room.process_mode = PROCESS_MODE_PAUSABLE
	room.visible = false
	port.add_child(room)
	layer = Node2D.new()
	layer.process_mode = PROCESS_MODE_PAUSABLE
	port.add_child(layer)
	pause_key = PauseKey.new()
	pause_key.wanted.connect(_pause)
	port.add_child(pause_key)
	bar = Node2D.new()
	bar.draw.connect(func() -> void: pad.paint_prompts(bar))
	port.add_child(bar)
	card = Node2D.new()
	card.draw.connect(_paint_card)
	port.add_child(card)
	pad = Pad.new()
	pad.main = self
	add_child(pad)
	title()


func _exit_tree() -> void:
	Px.forget()


# ================================================================ the running order
func _put(v: Node2D, name_: String) -> void:
	if stage != null: stage.queue_free()
	stage = v
	phase = name_
	layer.add_child(v)


func fade(to: float, secs: float) -> void:
	_fade_to = to
	_fade_speed = 1.0 / maxf(0.01, secs)
	while not is_equal_approx(_fade, to): await get_tree().process_frame


func _swap(build: Callable, out := 0.35, back := 0.45) -> void:
	if _busy: return
	_busy = true
	await fade(1.0, out)
	Fx.mood(0.0)
	Fx.crt = 0.0
	build.call()
	await get_tree().process_frame
	_busy = false
	await fade(0.0, back)


func title() -> void:
	_swap(func() -> void:
		room.visible = false
		Game.day = 0
		Game.heat = 0.0
		var v := Title.new()
		v.chosen.connect(_on_title)
		_put(v, "title")
		_beds("mus_night", 0.8, 0.55))


func _on_title(what: String) -> void:
	match what:
		"continue":
			if Game.load_run(): morning()
			else: title()
		"new": intro()
		"options": open_menu(false)
		"quit": get_tree().quit()


func intro() -> void:
	_swap(func() -> void:
		var v := Intro.new()
		v.room = room
		v.done.connect(func(path: String) -> void:
			Game.begin(path, 0, true)
			morning())
		_put(v, "intro")
		_beds("", 0.0, 0.35))


func morning() -> void:
	var build := func() -> void:
		room.visible = true
		room.set_state("morning", true)
		var v := Morning.new()
		v.setup(room)
		v.finished.connect(terminal)
		_put(v, "morning")
		_beds("mus_desk", 0.7, 0.5)
	if _busy: return
	_busy = true
	await fade(1.0, 0.6)
	if stage != null:
		stage.queue_free()
		stage = null
	room.visible = false
	var d := Cal.parts(Game.day)
	_card = ["DAY %d" % Game.day, ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][d.weekday], _omen()]
	_card_t = 0.0
	Sfx.play("key3", 0.8)
	_fade = 0.0          # the card is black already
	_fade_to = 0.0
	await get_tree().create_timer(1.9).timeout
	_fade = 1.0
	_fade_to = 1.0
	_card_t = 99.0
	_busy = false
	await _swap(build, 0.01, 0.7)


## One dry line under the date.
func _omen() -> String:
	var left: int = (int(Game.flags.get("jury", 45)) if Game.act == 2 else Game.deadline) - Game.day
	if left == 0: return "Today, then."
	if left <= 5: return "%d day%s left." % [left, "" if left == 1 else "s"]
	if Game.heat >= Heat.WATCHED: return "There is a van outside."
	if Game.heat >= Heat.AUDIT: return "Someone has been through the bins."
	return ["Rain.", "Still raining.", "Rain, easing. Then rain.", "Drizzle, turning to rain.", "Rain expected. Rain received."][Game.day % 5]


func terminal() -> void:
	_swap(func() -> void:
		room.visible = false
		var v := Terminal.new()
		v.finished.connect(ledger)
		_put(v, "terminal")
		Fx.crt = 1.0
		_beds("mus_market", 0.55, 0.0))


func ledger() -> void:
	_swap(func() -> void:
		room.visible = true
		room.set_state("dusk", true)
		room.clock = 1080
		var v := Ledger.new()
		v.finished.connect(func() -> void:
			if Game.ending != "": ending()
			else: night())
		_put(v, "ledger")
		_beds("mus_dawn", 0.45, 0.35))


func night() -> void:
	_swap(func() -> void:
		room.visible = true
		room.set_state("night", true)
		room.clock = 1334
		var v := Night.new()
		v.finished.connect(sleep)
		_put(v, "night")
		_beds("mus_night", 0.7, 0.7)
		if Game.ending != "": ending.call_deferred())


func sleep() -> void:
	if Game.ending != "":
		ending()
		return
	Game.save()
	Game.next_day()
	morning()


func ending() -> void:
	while _busy: await get_tree().process_frame
	_swap(func() -> void:
		room.visible = false
		var v := Ending.new()
		v.id = Game.ending
		v.done.connect(func(w: String) -> void:
			Sfx.bed("waves", 0.0)
			if w == "new": intro()
			else: title())
		_put(v, "ending")
		_beds("", 0.0, 0.0 if Game.ending in ["kingpin", "whistleblower"] else 0.6)
		var bed: String = Ending.ALL[Game.ending].bed
		if bed != "": Sfx.bed(bed, 0.9), 1.4, 1.6)


func _beds(track: String, level: float, rain: float) -> void:
	Sfx.music(track, level)
	Sfx.bed("rain", rain)


# ================================================================ pause
## Asleep, tabbed away, or the gamepad went flat: the clocks stop.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and phase in ["morning", "terminal"]: pause_now()


func pause_now() -> void:
	_pause()


func _pause() -> void:
	if menu == null and phase in PauseKey.AT and not _busy: open_menu(true)


func open_menu(in_game: bool) -> void:
	if menu != null: return
	menu = Options.new()
	menu.in_game = in_game
	menu.closed.connect(close_menu)
	menu.abandon.connect(func() -> void:
		close_menu()
		title())
	port.add_child(menu)
	port.move_child(menu, bar.get_index())
	get_tree().paused = in_game
	if stage is View: stage.active = false


func close_menu() -> void:
	if menu == null: return
	menu.queue_free()
	menu = null
	get_tree().paused = false
	if stage is View: stage.active = true


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE:
			if menu != null: close_menu()
			elif stage is Morning and stage.tool != "": return
			else: _pause()
		elif ev.keycode == KEY_F11:
			Opts.fullscreen = not Opts.fullscreen
			Opts.store()


# ================================================================ every frame
func _process(dt: float) -> void:
	_fade = move_toward(_fade, _fade_to, dt * _fade_speed)
	_card_t += dt
	Fx.hit = move_toward(Fx.hit, 0.0, dt * 2.6)
	_crt = move_toward(_crt, Fx.crt, dt * 4.0)
	_heat = lerpf(_heat, clampf((Game.heat - 25.0) / 75.0, 0.0, 1.0) if phase in ["morning", "ledger", "night"] else 0.0, minf(1.0, dt * 2.0))
	Sfx.bed("drone", _heat * 0.8 if phase != "title" else 0.0)
	post.set_shader_parameter("fade", _fade)
	post.set_shader_parameter("heat", _heat)
	post.set_shader_parameter("crt", _crt)
	post.set_shader_parameter("glow", Fx.glow)
	post.set_shader_parameter("hit", Fx.hit)
	post.set_shader_parameter("shake", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * Fx.hit * 5.0 if Fx.hit > 0.02 else Vector2.ZERO)
	card.queue_redraw()
	bar.queue_redraw()
	pause_key.phase = "" if menu != null or _busy or (stage is Morning and (stage.raised != null or stage.directory.visible)) else phase
	_point()


func _paint_card() -> void:
	if _card_t > 90.0: return
	card.draw_rect(Rect2(0, 0, 640, 360), Color.BLACK)
	Px.text(card, "tim24b", Vector2(320, 142), _card[0], Color("e6dfcc"), 1)
	if _card_t > 0.35: Px.text(card, "tim14b", Vector2(320, 172), _card[1], Color("9a93a0"), 1)
	if _card_t > 0.8: Px.text(card, "tim10i", Vector2(320, 198), _card[2], Color("6d6878"), 1)


func _point() -> void:
	var want := "point"
	if menu == null and stage is Morning and not stage.directory.visible:
		if stage.tool != "" and not stage.carrying(): want = "none"
		elif stage.held != null: want = "grab"
		elif stage.item_at(stage.mouse) != null: want = "open"
	if want == _cursor and Opts.pad == _by_pad: return
	_cursor = want
	_by_pad = Opts.pad
	if DisplayServer.get_name() == "headless": return
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if want == "none" or Opts.pad else Input.MOUSE_MODE_VISIBLE
	if want != "none": Input.set_custom_mouse_cursor(load("res://assets/art/cur_%s.png" % want), Input.CURSOR_ARROW, Vector2(18, 3) if want == "point" else Vector2(24, 24))
