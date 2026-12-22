class_name Registry
extends View
## The Exchange Registry, running on the desk monitor. Mouse or keyboard.

signal looked_up(cid: String)
signal officers_seen(cid: String)
signal go_trade
signal lean_in                 # touch and gamepad: show me the list properly

var r := Db.rect("screen")
var query := ""
var top := 0
var open_id := ""
var page := "PROFILE"
var visited := {}
var status := ""
var trade_ready := false
var scrolling := false
var _top0 := 0                 # where the list stood when the drag began
var _roll := 0.0               # rows a second, after a flick
var _row := 0.0
var _y := 0.0
var morning: Node = null       # asks the desk whether a paper is lying over the glass


func _hit(p: Vector2) -> String:
	if morning != null and morning.covers(p): return ""
	return super(p)


func matches() -> Array:
	var q := query.to_upper()
	var out := Db.companies.filter(func(c: Dictionary) -> bool: return q == "" or c.id.begins_with(q) or String(c.name).to_upper().contains(q))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name < b.name)
	return out


func paint() -> void:
	draw_rect(r, Px.CRT_BG)
	var x := r.position.x + 6
	var y := r.position.y + 5
	if open_id == "": _list(x, y)
	else: _record(x, y)
	# status line
	var b := r.end.y - 14
	draw_rect(Rect2(r.position.x + 5, b - 2, r.size.x - 10, 1), Px.CRT_DARK)
	Px.text(self, "fix5x8", Vector2(x, b + 1), "CASH " + Cal.money(Game.cash), Px.CRT_DIM)
	var tr := Rect2(r.end.x - 66, b, 60, 11)
	button("trade", tr, "TRADE >", Px.AMBER if trade_ready else Px.CRT_DIM, Px.CRT_BG, true, "fix5x8")


func _list(x: float, y: float) -> void:
	Px.text(self, "fix5x8", Vector2(x, y), "EXCHANGE REGISTRY", Px.CRT)
	draw_rect(Rect2(x, y + 10, r.size.x - 12, 11), Px.CRT_DARK)
	zone("find", Rect2(x, y + 10, r.size.x - 12, 11), Opts.leans())
	var blink := "_" if fmod(Time.get_ticks_msec() / 450.0, 2.0) < 1.0 else " "
	Px.text(self, "fix5x8", Vector2(x + 2, y + 12), ("FIND: " + query + blink) if query != "" else "FIND: " + blink + ("  TAP FOR THE LIST" if Opts.touch else ("  Y FOR THE LIST" if Opts.pad else "  TYPE, OR CLICK BELOW")), Px.CRT if query != "" else Px.CRT_DIM)
	var list := matches()
	top = clampi(top, 0, maxi(0, list.size() - 8))
	for i in range(top, mini(list.size(), top + 8)):
		var c: Dictionary = list[i]
		var q := Rect2(x, y + 23 + (i - top) * 10, r.size.x - 20, 10)
		var hot := zone("co:" + c.id, q)
		if hot: draw_rect(q, Px.CRT_DIM)
		var col := Px.CRT_BG if hot else (Px.CRT if not visited.has(c.id) else Px.CRT_DIM)
		Px.text(self, "fix5x8", q.position + Vector2(2, 1), c.name, col)
		Px.text(self, "fix5x8", Vector2(q.end.x - 2, q.position.y + 1), c.id, col, 2)
	if list.is_empty():
		Px.text(self, "fix5x8", Vector2(r.get_center().x, y + 52), "NO SUCH LISTING", Px.HOT, 1)
	if list.size() > 8:
		var track := _track()
		zone("bar", track.grow_individual(3, 0, 5, 0))
		draw_rect(track, Px.CRT_DARK)
		draw_rect(Rect2(track.position.x, track.position.y + 80.0 * top / list.size(), 5, 80.0 * 8 / list.size()), Px.CRT_DIM)


func _track() -> Rect2:
	return Rect2(r.end.x - 11, r.position.y + 28, 5, 80)


## The list moves with the hand, a row at a time, and coasts after a flick.
func tick(dt: float) -> void:
	if scrolling and pressing:
		_roll = lerpf(_roll, (_y - mouse.y) / 10.0 / maxf(dt, 0.001), 0.35)
		_y = mouse.y
	elif absf(_roll) > 2.0:
		_row += _roll * dt
		top += int(_row)
		_row -= int(_row)
		_roll *= exp(-3.5 * dt)
	else: _roll = 0.0


func pressed(id: String) -> void:
	_top0 = top
	_roll = 0.0
	_y = mouse.y
	scrolling = false
	if id == "bar": dragged(Vector2.ZERO)


func dragged(d: Vector2) -> void:
	if open_id != "": return
	var n := matches().size()
	if n <= 8: return
	if down == "bar": top = clampi(roundi((mouse.y - _track().position.y) / 80.0 * n - 4.0), 0, n - 8)
	elif scrolling or (absf(d.y) > 5.0 and Rect2(r.position + Vector2(0, 15), r.size - Vector2(0, 30)).has_point(press_at) and _hit(press_at) != ""):
		if not scrolling: _y = mouse.y
		scrolling = true
		down = ""                # this is a scroll, not a choice
		var to := clampi(_top0 - roundi(d.y / 10.0), 0, n - 8)
		if to != top: Sfx.play("notch", 0.25, 1.3)
		top = to


func released(_id: String) -> void:
	if not scrolling: _roll = 0.0


func _record(x: float, y: float) -> void:
	var c: Dictionary = Db.by_id[open_id]
	button("back", Rect2(x, y, 34, 11), "< ALL", Px.CRT, Px.CRT_BG, true, "fix5x8")
	button("tab:PROFILE", Rect2(x + 40, y, 48, 11), "PROFILE", Px.CRT if page == "PROFILE" else Px.CRT_DIM, Px.CRT_BG, true, "fix5x8")
	button("tab:OFFICERS", Rect2(x + 92, y, 54, 11), "OFFICERS", Px.CRT if page == "OFFICERS" else Px.CRT_DIM, Px.CRT_BG, true, "fix5x8")
	if page == "PROFILE":
		draw_texture_rect_region(Px.tex("logos"), Rect2(x + 2, y + 19, 26, 26), Rect2(c.index * 26, 0, 26, 26), Px.CRT)
		Px.text(self, "fix10x20", Vector2(x + 36, y + 21), c.id, Px.CRT)
		var rows := [["NAME", c.name], ["SECTOR", Db.SECTOR_NAME[c.sector]], ["STREET", c.address], ["LAST", "$%.2f" % float(Game.prices.get(c.id, c.price))]]
		for i in rows.size():
			Px.text(self, "fix5x8", Vector2(x + 2, y + 54 + i * 12), rows[i][0], Px.CRT_DIM)
			Px.text(self, "fix6x10", Vector2(x + 38, y + 53 + i * 12), rows[i][1], Px.CRT)
	else:
		for i in 2:
			var o: Dictionary = c.officers[i]
			var yy := y + 15 + i * 37
			var cell: Array = Db.signatures["%s:%d" % [open_id, i]]
			draw_rect(Rect2(x, yy, 94, 27), Px.CRT_DARK)
			draw_texture_rect_region(Px.tex("signatures"), Rect2(x + 1, yy + 1, 92, 26), Rect2(cell[0] * 92, cell[1] * 26, 92, 26), Px.CRT)
			Px.text(self, "fix5x7", Vector2(x + 97, yy + 1), "CURRENT", Px.CRT_DIM)
			var w := Px.lines("fix5x7", String(o.title).to_upper(), 72)
			for j in w.size(): Px.text(self, "fix5x7", Vector2(x + 97, yy + 10 + j * 8), w[j], Px.CRT)
			Px.text(self, "fix5x7", Vector2(x + 1, yy + 28), String(o.name).to_upper(), Px.CRT)
		Px.text(self, "fix5x7", Vector2(x + 1, y + 91), String(c.former.name).to_upper(), Px.HOT)
		Px.text(self, "fix5x7", Vector2(r.end.x - 7, y + 91), "LEFT " + c.former.left, Px.HOT, 2)


func show_company(id: String) -> void:
	open_id = id
	page = "PROFILE"
	query = ""
	looked_up.emit(id)
	visited[id] = true


func clicked(id: String) -> void:
	Sfx.play("key%d" % (randi() % 3 + 1), 0.7)
	if id == "trade": go_trade.emit()
	elif id == "find" or Opts.touch and (id == "back" or id.begins_with("co:")): lean_in.emit()
	elif id == "back": open_id = ""
	elif id.begins_with("tab:"):
		page = id.substr(4)
		if page == "OFFICERS": officers_seen.emit(open_id)
	elif id.begins_with("co:"): show_company(id.substr(3))


func wheel(d: int) -> void:
	if r.has_point(mouse): top += d * 2


func key(ev: InputEventKey) -> void:
	if ev.keycode == KEY_BACKSPACE:
		if open_id != "": open_id = ""
		else: query = query.left(-1)
		Sfx.play("key2", 0.6)
	elif ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
		var m := matches()
		if open_id == "" and query != "" and m.size() >= 1: show_company(m[0].id)
		Sfx.play("key3", 0.8)
	elif ev.keycode == KEY_ESCAPE: pass
	elif ev.unicode > 32 and ev.unicode < 127 or (ev.keycode == KEY_SPACE and query != ""):
		if open_id != "": open_id = ""
		if query.length() < 18: query += char(ev.unicode).to_upper()
		top = 0
		Sfx.play("key%d" % (randi() % 3 + 1), 0.6)
