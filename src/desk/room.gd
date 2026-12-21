class_name Room
extends Node2D
## The desk that is always there: lighting states, weather, clock, calendar, scanner and the debt note.

const TINTS := {"morning": Color(0.93, 0.95, 1.0), "market": Color(0.97, 0.98, 1.0), "dusk": Color(1.0, 0.87, 0.74), "night": Color(0.60, 0.66, 0.88), "raid": Color(0.7, 0.45, 0.7), "dark": Color(0.25, 0.28, 0.42)}
const CITY := {"morning": "morning", "market": "market", "dusk": "dusk", "night": "night", "raid": "night", "dark": "night"}

var state := "morning"
var mix := 1.0
var clock := 420.0            # what the wall clock shows
var crt_on := true
var crt_lines: Array = []     # idle text for the monitor when no view is using it
var _old := "morning"
var _city: Array[Sprite2D] = []
var _bg: Array[Sprite2D] = []
var _front: Node2D
var _flash := 0.0
var _thunder := 14.0
var _hand := 420.0


func _ready() -> void:
	var win := Db.rect("window")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/fx/rain.gdshader")
	mat.set_shader_parameter("px", Vector2(240, 200))
	for i in 2:
		var c := Sprite2D.new()
		c.centered = false
		c.position = Vector2(win.position.x - 18, win.end.y - 176)
		c.material = mat
		add_child(c)
		_city.append(c)
	for i in 2:
		var b := Sprite2D.new()
		b.centered = false
		add_child(b)
		_bg.append(b)
	_front = Node2D.new()
	_front.draw.connect(_paint)
	add_child(_front)
	var glass := ColorRect.new()
	var r := Db.rect("screen")
	glass.position = r.position
	glass.size = r.size
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://src/fx/crt.gdshader")
	m.set_shader_parameter("px", r.size)
	glass.material = m
	glass.name = "Glass"
	add_child(glass)
	set_state("morning", true)


func set_state(s: String, now := false) -> void:
	_old = state
	state = s
	mix = 1.0 if now else 0.0
	for i in 2:
		var n := _old if i == 0 else s
		_bg[i].texture = Px.tex("desk_" + n)
		_city[i].texture = Px.tex("city_" + CITY[n])
	_apply()


func tint() -> Color:
	return TINTS[_old].lerp(TINTS[state], mix)


func _apply() -> void:
	_bg[1].modulate.a = mix
	_city[1].modulate.a = 1.0
	_city[0].visible = mix < 1.0
	_city[1].visible = mix >= 0.5
	_bg[0].visible = mix < 1.0


func _process(dt: float) -> void:
	if not visible: return
	if mix < 1.0:
		mix = minf(1.0, mix + dt * 0.8)
		_apply()
	var h := clampf(Game.heat / 100.0, 0.0, 1.0)
	_city[0].material.set_shader_parameter("heavy", 0.25 + h * 0.75)
	_thunder -= dt
	if _thunder <= 0.0:
		_thunder = randf_range(24.0, 60.0) * (1.3 - h)
		if not Opts.calm: _flash = 1.0
		get_tree().create_timer(randf_range(0.4, 1.6)).timeout.connect(func() -> void: Sfx.play("thunder", 0.25 + h * 0.5, randf_range(0.85, 1.1)))
	_flash = maxf(0.0, _flash - dt * (6.0 if _flash > 0.55 else 1.6))
	_city[0].material.set_shader_parameter("flash", _flash * 0.8)
	_hand = lerpf(_hand, clock, minf(1.0, dt * 7.0))
	_front.queue_redraw()


func _paint() -> void:
	var t := tint()
	var f := _front
	# clock
	var c := Db.rect("clockface").get_center().round()
	var ink := Color("2a2430") * Color(t.r, t.g, t.b)
	for i in 12:
		var a := i * TAU / 12
		f.draw_rect(Rect2((c + Vector2(sin(a), -cos(a)) * 15).round(), Vector2(1, 1)), ink)
	var m := _hand / 60.0
	_hand_line(f, c, m * TAU, 12, ink)
	_hand_line(f, c, m / 12.0 * TAU, 7, ink)
	f.draw_rect(Rect2(c, Vector2(1, 1)), Px.RED)
	# calendar
	var k := Db.rect("calendar")
	var d := Cal.parts(maxi(1, Game.day))
	Px.text(f, "fix4x6", Vector2(k.get_center().x, 8), "%s %d" % [Cal.MON[d.month - 1], d.year], Color(1, 0.9, 0.85) * t, 1)
	Px.text(f, "tim24b", Vector2(k.get_center().x, 18), str(d.day), Color("3a2c34") * t, 1)
	Px.text(f, "helv8b", Vector2(k.get_center().x, 46), Cal.DOW[d.weekday], Px.RED * t, 1)
	Px.text(f, "fix4x6", Vector2(k.get_center().x, 60), "DAY %d" % maxi(1, Game.day), Color("5a4c54") * t, 1)
	# debt note, taped over the photograph
	if Game.day > 0:
		var n := Rect2(580, 12, 50, 50)
		f.draw_rect(Rect2(n.position + Vector2(1, 2), n.size), Color(0, 0, 0, 0.35))
		f.draw_rect(n, Color("e6cf5a") * t)
		f.draw_rect(Rect2(n.position, Vector2(n.size.x, 7)), Color("cdb548") * t)
		var act2 := Game.act == 2
		Px.text(f, "helv8b", Vector2(n.get_center().x, 21), "GOAL" if act2 else "OWED", Color("5c4a18") * t, 1)
		Px.text(f, "helv10b", Vector2(n.get_center().x, 31), "$50M" if act2 else Cal.cash(Game.debt), Color("8c1f1a") * t, 1)
		var left: int = (int(Game.flags.get("jury", 45)) if act2 else Game.deadline) - Game.day
		Px.text(f, "helv8b", Vector2(n.get_center().x, 48), "%d DAY%s" % [left, "" if left == 1 else "S"] if left > 0 else "TODAY", (Px.RED if left <= 5 else Color("5c4a18")) * t, 1)
	# tips waiting for their day, pinned under the calendar
	var i_pin := 0
	for p: Dictionary in Game.pending:
		if i_pin >= 4: break
		var n := Rect2(512 + (i_pin % 2) * 61, 78 + (i_pin / 2) * 15, 58, 12)
		var now := int(p.due) == Game.day
		f.draw_rect(Rect2(n.position + Vector2(1, 2), n.size), Color(0, 0, 0, 0.3))
		f.draw_rect(n, (Color("f0b45a") if now else Color("d8d2c0")) * t)
		f.draw_rect(Rect2(n.position + Vector2(28, -1), Vector2(2, 3)), Px.RED * t)
		Px.text(f, "fix4x6", n.position + Vector2(4, 4), "%s %s" % [p.company, "TODAY" if now else Cal.short(p.due).left(6)], Px.INK * t)
		i_pin += 1
	# scanner: ten LEDs of trouble
	var s := Db.rect("scanface")
	var lit := ceili(Game.heat / 10.0)
	for i in 10:
		var on := i < lit
		if Game.heat >= Heat.WATCHED and fmod(Time.get_ticks_msec() / 300.0, 2.0) < 1.0 and i == lit - 1: on = false
		var col := Color("4ee06a") if i < 3 else (Px.AMBER if i < 6 else Px.HOT)
		var q := Rect2(s.position.x + 3 + i * 5, s.position.y + 2, 4, 4)
		f.draw_rect(q, col if on else Color(col, 0.13))
		if on: f.draw_rect(q.grow(1), Color(col, 0.16))
	# monitor when idle
	if crt_on and not crt_lines.is_empty():
		var r := Db.rect("screen")
		f.draw_rect(r, Px.CRT_BG)
		var y := r.position.y + 14
		for l: String in crt_lines:
			Px.text(f, "fix6x13b", Vector2(r.get_center().x, y), l, Px.CRT, 1)
			y += 16
	elif not crt_on: f.draw_rect(Db.rect("screen"), Color("020504"))


func _hand_line(f: Node2D, c: Vector2, a: float, l: float, col: Color) -> void:
	f.draw_line(c + Vector2(0.5, 0.5), c + Vector2(0.5, 0.5) + Vector2(sin(a), -cos(a)) * l, col, 1.0)
