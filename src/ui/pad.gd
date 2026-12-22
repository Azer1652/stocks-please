class_name Pad
extends Node2D
## A gamepad's hand on the desk. The stick moves it, the D-pad jumps it from thing to thing, and what it does
## reaches the screens as ordinary mouse events, so they need to know very little about it.
## Screens may answer: targets(), home(), place(), back_id(), nudge(dir), pad(button), prompts(), free_hand().

const SPEED := 330.0           # pixels a second on the 640x360 picture, stick fully over
const DEAD := 0.18
const FACE := {"A": Color("5fae5a"), "B": Color("c8483c"), "X": Color("4a78c8"), "Y": Color("d2a63a")}

var main: Node
var at := Vector2(320, 180)
var down := false
var _stick := Vector2.ZERO
var _look := Vector2.ZERO
var _roll := 0.0
var _dir := Vector2.ZERO       # the way a held D-pad (or a stick in a menu) keeps going
var _again := 0.0
var _trigger := [false, false]
var _screen: Node = null
var _place := ""
var _guard := 0.0              # no presses for a moment after a screen changes under the thumb
var _thump := 0.0
var _joy := 0
var _hand := Sprite2D.new()


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_hand.centered = false
	_hand.visible = false
	add_child(_hand)
	Input.joy_connection_changed.connect(func(_id: int, here: bool) -> void:
		if not here and Opts.pad: main.pause_now())


## The screen that has the player's attention.
func top() -> Node:
	if main.menu != null: return main.menu
	if main.stage is Morning and main.stage.directory.visible: return main.stage.directory
	return main.stage if is_instance_valid(main.stage) else null


# ================================================================ from the pad
func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadMotion: _axis(ev)
	elif ev is InputEventJoypadButton:
		if ev.pressed: _wake(ev.device)
		_button(ev.button_index, ev.pressed)


func _wake(id: int) -> void:
	_joy = id
	if Opts.pad: return
	Opts.pad = true
	Opts.touch = false
	_screen = null


func _axis(ev: InputEventJoypadMotion) -> void:
	if absf(ev.axis_value) > 0.45: _wake(ev.device)
	match ev.axis:
		JOY_AXIS_LEFT_X: _stick.x = ev.axis_value
		JOY_AXIS_LEFT_Y: _stick.y = ev.axis_value
		JOY_AXIS_RIGHT_X: _look.x = ev.axis_value
		JOY_AXIS_RIGHT_Y: _look.y = ev.axis_value
		JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT:
			# a full squeeze, and all the way back before the next one
			var i := 0 if ev.axis == JOY_AXIS_TRIGGER_LEFT else 1
			if ev.axis_value > 0.75 and not _trigger[i]:
				_trigger[i] = true
				_wake(ev.device)
				_send("LT" if i == 0 else "RT")
			elif ev.axis_value < 0.3: _trigger[i] = false


func _button(b: int, on: bool) -> void:
	var d: Vector2 = {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}.get(b, Vector2.ZERO)
	if d != Vector2.ZERO:
		if on: _hold(d)
		elif _dir == d: _dir = Vector2.ZERO
		return
	if b == JOY_BUTTON_A:
		if on and _guard <= 0.0: _press(true)
		elif not on and down: _press(false)
		return
	if not on: return
	match b:
		JOY_BUTTON_B: back()
		JOY_BUTTON_START:
			if main.menu != null: main.close_menu()
			else: main.pause_now()
		JOY_BUTTON_X: _send("X")
		JOY_BUTTON_Y: _send("Y")
		JOY_BUTTON_LEFT_SHOULDER: _send("LB")
		JOY_BUTTON_RIGHT_SHOULDER: _send("RB")
		JOY_BUTTON_BACK: _send("VIEW")


func _send(name_: String) -> void:
	var v := top()
	if v != null and not main._busy and _guard <= 0.0: v.pad(name_)


func back() -> void:
	var v := top()
	if v == null or down: return
	if v is View and v.back_id() != "": v.clicked(v.back_id())
	else: v.pad("B")


func _hold(d: Vector2) -> void:
	_dir = d
	_again = 0.34
	jump(d)


# ================================================================ moving
func jump(d: Vector2) -> void:
	var v := top()
	if v == null or main._busy: return
	if not down and v.nudge(d): return
	var to := next_from(at, d, v.targets())
	if to == at: return
	_go(to)
	Sfx.play("notch", 0.18, 1.5)


## The nearest target in a direction, or where we already are. Sideways distance counts double.
static func next_from(from: Vector2, d: Vector2, list: Array) -> Vector2:
	var best := from
	var score := INF
	for r: Rect2 in list:
		var c := r.get_center()
		if r.has_point(from) or (c - from).dot(d) < 1.5: continue
		var near := from.clamp(r.position, r.end) - from
		var side := absf(near.y) if d.x != 0.0 else absf(near.x)
		var skew := absf(c.y - from.y) if d.x != 0.0 else absf(c.x - from.x)
		var s := maxf(0.0, near.dot(d)) + side * 2.2 + skew * 0.15
		if s < score:
			score = s
			best = c
	return best


func _go(to: Vector2) -> void:
	to = to.clamp(Vector2(1, 1), Vector2(638, 358))
	var ev := InputEventMouseMotion.new()
	ev.device = Opts.PAD_DEVICE
	ev.position = to
	ev.global_position = to
	ev.relative = to - at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	at = to
	main.port.push_input(ev)


func _press(on: bool) -> void:
	down = on
	var ev := InputEventMouseButton.new()
	ev.device = Opts.PAD_DEVICE
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = on
	ev.position = at
	ev.global_position = at
	main.port.push_input(ev)


func _process(dt: float) -> void:
	_draw_hand()
	if not Opts.pad:
		if down: _press(false)
		_dir = Vector2.ZERO
		return
	_guard = maxf(0.0, _guard - dt)
	if Fx.hit > _thump + 0.15 and not Opts.calm: Input.start_joy_vibration(_joy, minf(1.0, Fx.hit * 0.5), minf(1.0, Fx.hit * 0.7), 0.12 + 0.16 * Fx.hit)
	_thump = Fx.hit
	var v := top()
	if v == null: return
	_settle(v)
	var tilt := _stick.length()
	if v.free_hand():
		if tilt > DEAD:
			var k := clampf((tilt - DEAD) / (1.0 - DEAD), 0.0, 1.0)
			_go(at + _stick / tilt * k * k * SPEED * dt)
		if absf(_look.y) > 0.3:
			_roll += _look.y * dt * 14.0
			if absf(_roll) >= 1.0:
				v.scroll(int(_roll))
				_roll -= int(_roll)
	elif tilt > 0.6 and _dir == Vector2.ZERO and _again <= 0.0:       # in a menu the stick is another D-pad
		_hold(Vector2(signf(_stick.x), 0) if absf(_stick.x) > absf(_stick.y) else Vector2(0, signf(_stick.y)))
		_dir = Vector2.ZERO
	if tilt < 0.4 and _dir == Vector2.ZERO: _again = 0.0
	_again -= dt / Engine.time_scale      # a thumb does not speed up with the game
	if _dir != Vector2.ZERO and _again <= 0.0:
		_again = 0.10
		jump(_dir)
	if v is Morning and v.send_hand != Vector2.INF:
		_go(v.send_hand)
		v.send_hand = Vector2.INF


## Never leave the hand pointing at nothing when there is something to choose.
func _settle(v: Node) -> void:
	if main._busy: return           # the curtain is down
	var p: String = v.place()
	var fresh := v != _screen or p != _place
	if fresh:
		_screen = v
		_place = p
		_guard = 0.3
		if down: _press(false)
	if down: return
	if not fresh and (v.free_hand() or v.targets().any(func(r: Rect2) -> bool: return r.has_point(at))): return
	var h: Vector2 = v.home()
	if h.x >= 0.0 and h != at:
		_go(h)
		_guard = maxf(_guard, 0.25)
	elif fresh: _go(at)


func _draw_hand() -> void:
	_hand.visible = Opts.pad and top() != null and main._cursor != "none" and main._fade < 0.5 and main._card_t > 90.0
	if not _hand.visible: return
	_hand.texture = Px.tex("cur_" + (main._cursor if main._cursor != "" else "point"))
	_hand.position = at * 3.0 - (Vector2(18, 3) if main._cursor in ["point", ""] else Vector2(24, 24))


# ================================================================ what the buttons look like
## Draws a button at its left middle and returns how wide it was.
static func glyph(ci: CanvasItem, p: Vector2, name_: String) -> float:
	p = p.round()
	var dark := Color("10131c")
	var pale := Color("e6dfcc")
	if FACE.has(name_):
		var c := p + Vector2(5.5, 0.5)
		ci.draw_circle(c, 6.0, dark)
		ci.draw_circle(c, 5.0, FACE[name_])
		Px.text(ci, "fix5x8", p + Vector2(3, -4), name_, dark if name_ == "Y" else Color.WHITE)
		return 12.0
	if name_.begins_with("PAD"):
		for r: Rect2 in [Rect2(4, -5, 3, 11), Rect2(0, -1, 11, 3)]: ci.draw_rect(Rect2(p + r.position, r.size).grow(1), dark)
		for r: Rect2 in [Rect2(4, -5, 3, 11), Rect2(0, -1, 11, 3)]: ci.draw_rect(Rect2(p + r.position, r.size), pale)
		var off: Array = {"PADX": [Rect2(4, -5, 3, 4), Rect2(4, 2, 3, 4)], "PADY": [Rect2(0, -1, 4, 3), Rect2(7, -1, 4, 3)]}.get(name_, [])
		for r: Rect2 in off: ci.draw_rect(Rect2(p + r.position, r.size), Color("5b6070"))
		return 12.0
	var w := 15.0
	ci.draw_rect(Rect2(p + Vector2(-1, -5), Vector2(w + 1, 11)), dark)
	ci.draw_rect(Rect2(p + Vector2(0, -4), Vector2(w - 1, 9)), pale)
	if name_ == "MENU":
		for i in 3: ci.draw_rect(Rect2(p + Vector2(4, -2 + i * 2), Vector2(6, 1)), dark)
	elif name_ == "VIEW":
		Px.frame(ci, Rect2(p + Vector2(3, -3), Vector2(6, 5)), dark)
		ci.draw_rect(Rect2(p + Vector2(6, 0), Vector2(6, 4)), dark)
	else: Px.text(ci, "fix5x8", p + Vector2(2, -4), name_, dark)
	return w + 1.0


## The line of prompts along the bottom of the picture.
func paint_prompts(ci: CanvasItem) -> void:
	var v := top()
	if not Opts.pad or v == null or main._busy: return
	var list: Array = v.prompts()
	if list.is_empty(): return
	var w := 8.0
	for q: Array in list: w += _width(q[0]) + 3 + Px.width("fix5x8", q[1]) + 10
	w -= 8.0
	var x := roundf(320.0 - w / 2.0)
	ci.draw_rect(Rect2(x, 346, w, 14), Color(0.02, 0.03, 0.06, 0.88))
	x += 5
	for q: Array in list:
		for g: String in q[0].split(" "): x += glyph(ci, Vector2(x, 353), g)
		x += 3
		x += Px.text(ci, "fix5x8", Vector2(x, 349), q[1], Color("e6dfcc")) + 10


static func _width(names: String) -> float:
	var w := 0.0
	for g in names.split(" "): w += 12.0 if FACE.has(g) or g.begins_with("PAD") else 16.0
	return w
