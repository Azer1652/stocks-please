class_name View
extends Node2D
## A screen that redraws every frame and declares its clickable areas while drawing.
## zone("buy", rect) during _draw() is all it takes for clicked("buy") to arrive later.

var zones: Array = []         # [{id, rect, on}] in draw order; the last one drawn is on top
var hover := ""
var down := ""
var mouse := AWAY if Opts.touch else Vector2(320, 180)
var press_at := Vector2.ZERO
var pressing := false
var active := true

const AWAY := Vector2(-99, -99)
const SLOP := 9.0             # how far outside a button a finger may land


func _process(dt: float) -> void:
	if not visible: return
	tick(minf(dt, 0.25))      # a phone or a Deck that was asleep must not wake up at the closing bell
	queue_redraw()


func _draw() -> void:
	zones.clear()
	paint()
	hover = _hit(mouse) if active else ""


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if ev is InputEventMouse:
		Opts.feel(ev)
		mouse = ev.position
	if not active:
		pressing = false
		down = ""
		return
	if ev is InputEventMouseMotion:
		if pressing: dragged(mouse - press_at)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			press_at = mouse
			pressing = true
			down = _hit(mouse)
			pressed(down)
		elif pressing:
			var up := _hit(mouse)
			var was := down
			down = ""
			pressing = false
			if Opts.touch: mouse = AWAY      # a lifted finger points at nothing
			released(was)
			if was != "" and was == up: clicked(was)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		wheel(1 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT: right_click()
	elif ev is InputEventKey and ev.pressed: key(ev)


func _hit(p: Vector2) -> String:
	for i in range(zones.size() - 1, -1, -1):
		if zones[i].rect.has_point(p): return zones[i].id if zones[i].on else ""
	if not Opts.touch: return ""
	var best := ""
	var near := SLOP
	for z: Dictionary in zones:
		var d := p.distance_to(p.clamp(z.rect.position, z.rect.end))
		if z.on and d < near:
			near = d
			best = z.id
	return best


func zone(id: String, r: Rect2, on := true) -> bool:
	zones.append({"id": id, "rect": r, "on": on})
	return hover == id and on


func zone_center(id: String) -> Vector2:
	for z: Dictionary in zones:
		if z.id == id and z.on: return z.rect.get_center()
	return Vector2(-1, -1)


## A flat text button. Returns true while hovered.
func button(id: String, r: Rect2, label: String, fg: Color, bg: Color, on := true, font := "fix6x10") -> bool:
	var hot := zone(id, r, on)
	var c := fg if on else Px.dim(fg, 0.35)
	if hot: Px.box(self, r, fg, fg)
	else: Px.box(self, r, bg, c)
	var push := 1 if down == id and hot else 0
	Px.text(self, font, Vector2(r.get_center().x, r.position.y + floorf((r.size.y - Px.height(font)) / 2.0) + push), label, (bg if bg.a > 0.5 else Px.CRT_BG) if hot else c, 1)
	return hot


# -- override these --
func tick(_dt: float) -> void: pass
func paint() -> void: pass
func pressed(_id: String) -> void: pass       # "" when it was nothing in particular
func dragged(_from_press: Vector2) -> void: pass
func released(_id: String) -> void: pass
func clicked(_id: String) -> void: pass
func wheel(_dir: int) -> void: pass
func right_click() -> void: pass
func key(_ev: InputEventKey) -> void: pass

# -- and for a gamepad --
func free_hand() -> bool: return false         # false: a menu, so the hand only ever rests on buttons
func place() -> String: return ""              # changes when a different set of buttons is on show
func back_id() -> String: return ""            # what B presses
func nudge(_dir: Vector2) -> bool: return false     # the D-pad does something here other than move on
func pad(_button: String) -> void: pass
func scroll(_rows: int) -> void: pass


func targets() -> Array:
	return zones.filter(func(z: Dictionary) -> bool: return z.on).map(func(z: Dictionary) -> Rect2: return z.rect)


## Where the hand goes when this comes up; AWAY while there is nothing to choose.
func home() -> Vector2:
	for z: Dictionary in zones:
		if z.on: return z.rect.get_center()
	return AWAY


func prompts() -> Array:
	var out := [["A", "CHOOSE" if hover != "" else "GO ON"]]
	if back_id() != "": out.append(["B", "BACK"])
	return out
