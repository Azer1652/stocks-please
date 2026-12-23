class_name Morning
extends Node2D
## Phase one. Take a fax, find the lie, then trade on it or shred it before the bell.

signal finished

const SLOT := Rect2(6, 158, 210, 50)
const SHRED := Rect2(564, 194, 76, 84)
const TRAY := Rect2(558, 282, 82, 78)
const FAX := Rect2(436, 108, 132, 70)
const HOMES := {"pen": Rect2(48, 206, 14, 78), "torch": Rect2(14, 208, 24, 74), "loupe": Rect2(10, 280, 56, 96)}
const REACH := {"torch": 30.0, "loupe": 21.0}

var room: Room
var registry: Registry
var bubble: Bubble
var items: Node2D
var tool := ""
var held: Node2D = null
var grab := Vector2.ZERO
var press_at := Vector2.ZERO
var moved := false
var mouse := Vector2(320, 200)
var ticking := false
var leaving := false
var confirm := 0.0
var step := 0
var _lens: Polygon2D
var _lens_for := ""
var _ghosts: Node2D
var _under: Node2D
var _over: Node2D
var _strips: Array = []
var _ring := 0.0
var _seen := 0.0
var _warned := false
var _clock_pop := 0.0
var _clock_pop_text := ""
var _pay_pop := 0.0            # the bounty, rising out of the shredder
var _pay_text := ""
var _stroke := PackedVector2Array()     # what the pen has drawn on the sheet held up, so far
var _marked: Paper = null      # the sheet the pen is circling something on
# touch only
const TOOL_BAY := Rect2(0, 204, 72, 156)
const EDGE := 26.0             # a finger this close beside a sheet held up still means the sheet
var directory: Directory
var raised: Paper = null       # the sheet being held up to the eye
var aim := Vector2(120, 226)   # where the tool in hand points; under a mouse, the mouse
var _big: Paper                # its enlarged picture
var _lens_drag := false
var _on_big := false
var _beside := false
var _up_for := 0.0             # how long the sheet has been held up
var _since_touch := 9.0
var send_hand := Vector2.INF     # gamepad: where the hand should go next
var _sent: Paper = null


func setup(rm: Room) -> void:
	room = rm


func _ready() -> void:
	registry = Registry.new()
	registry.morning = self
	add_child(registry)
	registry.looked_up.connect(_on_lookup)
	registry.officers_seen.connect(_on_officers)
	registry.go_trade.connect(_on_trade)
	var glass: ColorRect = room.get_node("Glass").duplicate()
	add_child(glass)
	_under = Node2D.new()
	_under.draw.connect(_paint_under)
	add_child(_under)
	items = Node2D.new()
	add_child(items)
	_lens = Polygon2D.new()
	_lens.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_lens.visible = false
	add_child(_lens)
	_ghosts = Node2D.new()
	_lens.add_child(_ghosts)
	_big = Paper.new()
	_big.scale = Vector2(2, 2)
	_big.visible = false
	add_child(_big)
	_over = Node2D.new()
	_over.draw.connect(_paint_over)
	add_child(_over)
	bubble = Bubble.new()
	add_child(bubble)
	directory = Directory.new()
	directory.visible = false
	add_child(directory)
	registry.lean_in.connect(_lean_in)
	directory.closed.connect(func() -> void: directory.visible = false)
	directory.picked.connect(func(cid: String) -> void:
		directory.visible = false
		Sfx.play("key3", 0.8)
		registry.show_company(cid))
	Game.clock_moved.connect(_on_clock)
	_lay_out()


func _lay_out() -> void:
	var day := Game.day
	_add(Paper.make("news", {}, {"paper": Game.paper, "fluff": Game.fluff, "day": day, "t": str(day)}), Vector2(388, 196))
	var ord := Paper.make("orders", {}, {"day": day, "order": Game.order, "t": str(day)})
	if Game.path == "syndicate" and ord._orders_lines().size() > 0: _add(ord, Vector2(224, 196))
	_add(Paper.make("book", {}, {"day": day}), Vector2(90, 214))
	if Game.path == "straight": bubble.anchor = Vector2(331, 120)
	if Game.path == "straight" and day == 1 and Opts.hints:
		bubble.say("The Broker's phone is off. Read the paper, work out which company each story is about, then press TRADE.", 9.0)
	room.clock = Game.time


func _add(p: Node2D, pos: Vector2) -> void:
	p.position = pos.round()
	items.add_child(p)


# ================================================================ input
func covers(p: Vector2) -> bool:
	return directory.visible or item_at(p) != null or _big_has(p)


func _big_has(p: Vector2) -> bool:
	return raised != null and Rect2(_big.position, _big.size * 2.0).has_point(p)


## Can the sheet held up be written on? A finger needs no pen first: there is nothing else a touch could mean.
func can_mark() -> bool:
	return raised != null and not raised.tip.is_empty() and (tool == "pen" or Opts.touch)


## Touch only: the button that puts the sheet held up down again.
func _down_key() -> Rect2:
	return Rect2(_big.position.x - EDGE - 78, 322, 74, 34)


func _lean_in() -> void:
	directory.visited = registry.visited
	directory.on_fax = open_tips().map(func(t: Dictionary) -> String: return t.fax.company)
	directory.mouse = View.AWAY
	directory.visible = true


func raise(p: Paper) -> void:
	raised = p
	_up_for = 0.0
	_big.ghost_of(p)
	_big.refresh()
	_big.position = Vector2(634 - p.size.x * 2.0, maxf(4.0, 180.0 - p.size.y)).round()
	bubble.anchor = Vector2(113, 206)      # clear of the page
	items.move_child(p, -1)
	Sfx.play("paper_pick", 0.6, 0.9)


func put_down() -> void:
	if raised == null: return
	raised = null
	_big.visible = false
	bubble.anchor = Vector2(331, 120 if Game.path == "straight" else 176)
	Sfx.play("paper_drop", 0.5, 1.1)


## Hands full: whatever tool was in them is out of the way until the paper is down.
func carrying() -> bool:
	return held != null and moved


func item_at(p: Vector2) -> Node2D:
	for i in range(items.get_child_count() - 1, -1, -1):
		var n: Node2D = items.get_child(i)
		if n.has_meta("gone"): continue
		if n is Piece:
			if n.contains(p): return n
		elif Rect2(n.position, n.size).has_point(p) or (n.kind == "open_book" and Rect2(n.position + Vector2(0, -11), Vector2(n.size.x, 12)).has_point(p)): return n
	return null


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or leaving or directory.visible: return
	if ev is InputEventMouse:
		Opts.feel(ev)
		mouse = ev.position
		_since_touch = 0.0
		if not Opts.touch:
			aim = mouse
			if not Opts.pad: put_down()
		elif _lens_drag: _aim_lens()
	if ev is InputEventMouseMotion and _on_big:
		moved = moved or mouse.distance_to(press_at) > 8.0
		_stroke.append(mouse)
	elif ev is InputEventMouseMotion and held != null:
		if mouse.distance_to(press_at) > (7.0 if Opts.leans() else (5.0 if tool == "pen" else 3.0)) and not moved:
			put_down()
			moved = true
			Sfx.play("paper_pick", 0.6, randf_range(0.9, 1.1))
		if moved: _move_held()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed: _press()
		else: _release()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT: _put_tool_back()
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE and tool != "":
		_put_tool_back()
		get_viewport().set_input_as_handled()


## The lens floats above the finger, so the finger does not hide what it shows. Near the bottom of the
## screen there is no room below, so it swings round to the finger's left.
static func lens_offset(finger: Vector2) -> Vector2:
	return Vector2(0, -44).lerp(Vector2(-50, -4), smoothstep(230.0, 330.0, finger.y))


func _aim_lens() -> void:
	aim = (mouse + lens_offset(mouse)).clamp(Vector2(8, 8), Vector2(632, 352))


func _press() -> void:
	press_at = mouse
	moved = false
	if Opts.touch and raised != null and _up_for < 0.3: return      # the second tap of a double tap: neither marks it nor puts it away
	if Opts.touch and raised != null and _down_key().has_point(mouse):
		put_down()
		return
	_beside = Opts.touch and can_mark() and not _big_has(mouse) and Rect2(_big.position, _big.size * 2.0).grow(EDGE).has_point(mouse)
	if _big_has(mouse) or _beside:
		_on_big = true
		_stroke = PackedVector2Array([mouse])
		return
	_press_desk()


func _press_desk() -> void:
	if Opts.touch and tool in REACH and not Db.rect("screen").has_point(mouse) and not TOOL_BAY.has_point(mouse) and not (FAX.has_point(mouse) and item_at(mouse) == null):
		_lens_drag = true
		_aim_lens()
		return
	var it := item_at(mouse) if not (Opts.touch and tool in REACH) else null
	if it == null:
		if raised != null and not Db.rect("screen").has_point(mouse) and not TOOL_BAY.has_point(mouse): put_down()
		_press_fixed()
		return
	held = it
	_catch(it)
	grab = it.position - mouse
	if it is Piece:
		for p: Piece in _pieces(it.tip):
			if p.group != it.group: continue
			_catch(p)
			items.move_child(p, -1)
	items.move_child(it, -1)


func _move_held() -> void:
	var to := (mouse + grab).round()
	if held is Piece:
		var d: Vector2 = to - held.position
		for p: Piece in _pieces(held.tip):
			if p.group == held.group:
				p.position += d
				p.lift = 1.0
	else:
		held.position = to
		held.lift = 1.0


func _release() -> void:
	_lens_drag = false
	if _on_big:
		_on_big = false
		_tap_big()
		return
	if held == null: return
	var it := held
	held = null
	if it is Piece:
		for p: Piece in _pieces(it.tip): p.lift = 0.0
	else: it.lift = 0.0
	if not moved:
		_tap(it)
		return
	Sfx.play("paper_drop", 0.7, randf_range(0.9, 1.1))
	if it is Piece:
		_snap(it)
		return
	if SHRED.has_point(mouse): _drop_shred(it)
	elif TRAY.has_point(mouse): _drop_tray(it)
	elif SLOT.has_point(mouse): _drop_slot(it)
	else: it.position = Vector2(clampf(it.position.x, 24 - it.size.x, 616), clampf(it.position.y, 0, 338))


func _press_fixed() -> void:
	for t: String in HOMES:
		if has_tool(t) and HOMES[t].has_point(mouse):
			if tool == t: _put_tool_back()
			elif t == "pen" and Opts.touch: bubble.say("Tap what is wrong on it, or draw round it." if can_mark() else "Hold a paper up first. Then tap what is wrong on it.", 3.5)
			else:
				tool = t
				if Opts.touch: aim = HOMES[t].get_center() + Vector2(70, -30)
				if t in REACH: put_down()
				Sfx.play("uv" if t == "torch" else "snap", 0.6)
			return
	if FAX.has_point(mouse): _pull()
	elif tool != "" and TOOL_BAY.has_point(mouse): _put_tool_back()


func _put_tool_back() -> void:
	if tool != "": Sfx.play("snap", 0.35, 0.8)
	tool = ""


func has_tool(t: String) -> bool:
	if Game.path == "straight": return false
	return t == "pen" or (t == "torch" and Db.rule_active("UV", Game.day)) or (t == "loupe" and Db.rule_active("MICRO", Game.day))


## On the sheet held up a pen, or any finger, marks what it points at, and never puts the sheet away.
## What cannot be marked goes down at a tap or a swipe.
func _tap_big() -> void:
	if can_mark():
		var line := PackedVector2Array()
		for p: Vector2 in _stroke: line.append((p - _big.position) / 2.0)
		var f := _big.aimed_at(line)
		if f != "": _mark(raised, f, moved or Opts.touch)      # with a finger, once more means "yes, that one"
		elif _beside and not moved:      # beside it, and nothing near: that was meant for the desk
			_press_desk()
			if held != null: _release()
		return
	if moved:
		put_down()
		return
	var local := (mouse - _big.position) / 2.0
	if raised.kind == "open_book" and _big.field_near(local, 10.0, "tab.TURN") != "":
		raised.spread = (raised.spread + 1) % raised.pages()
		Sfx.play("page")
	else: put_down()


func _mark(p: Paper, f: String, keep := false) -> void:
	if f == "": return
	var was := p.circled
	for q: Paper in _papers(p.tip): q.circled = ""
	if was != f or keep:
		p.circled = f
		p.ink = 0.0 if was != f else 1.0
		_marked = p
		Sfx.play("scribble")


func _mark_on(t: Dictionary) -> String:
	var mark := ""
	for q: Paper in _papers(t):
		if q.circled != "": mark = q.circled
	return mark


## A click without a drag: open the book, turn a page, or use the pen.
func _tap(it: Node2D) -> void:
	if it is Piece:
		_snap(it)      # lying almost right already: a touch settles it
		return
	var p: Paper = it
	if Opts.leans() and p == raised:
		put_down()
		return
	if Opts.leans() and p.kind != "book" and (p.kind != "open_book" or p.field_near(mouse - p.position, 9.0, "tab.") == ""):
		raise(p)
		return
	put_down()
	var local := mouse - p.position
	if p.kind == "book":
		p.kind = "open_book"
		p.size = Paper.SIZES.open_book
		p.position = Vector2(clampf(p.position.x, 76, 296), 180)
		Sfx.play("page")
	elif p.kind == "open_book":
		var f := p.field_near(local, 9.0, "tab.") if Opts.leans() else p.field_at(local)
		if f == "tab.SHUT":
			p.kind = "book"
			p.size = Paper.SIZES.book
			p.position = Vector2(90, 214)
			Sfx.play("page", 0.8, 0.8)
		elif f == "tab.TURN":
			p.spread = (p.spread + 1) % p.pages()
			Sfx.play("page")
		elif f.begins_with("tab."):
			p.tab = f.substr(4)
			Sfx.play("page")
	elif tool == "pen" and not p.tip.is_empty(): _mark(p, p.field_at(local))


# ================================================================ a gamepad
func free_hand() -> bool: return true
func place() -> String: return ""
func home() -> Vector2: return FAX.get_center()
func nudge(_d: Vector2) -> bool: return false


func scroll(rows: int) -> void:
	if registry.open_id == "": registry.top += rows


func pad(b: String) -> void:
	if leaving: return
	match b:
		"B":
			if raised != null: put_down()
			elif tool != "": _put_tool_back()
		"X": _pull()
		"Y":
			if held == null: _lean_in()
		"VIEW":
			if held != null: return
			put_down()
			send_hand = registry.zone_center("trade")
		"LB", "RB":
			var roll := [""] + ["pen", "torch", "loupe"].filter(has_tool)
			if held != null or roll.size() < 2: return
			var t: String = roll[posmod(roll.find(tool) + (1 if b == "RB" else -1), roll.size())]
			if t == "":
				_put_tool_back()
				return
			tool = t
			if t in REACH: put_down()
			Sfx.play("uv" if t == "torch" else "snap", 0.6)
		"LT", "RT":
			if raised == null or held != null: return
			var p := raised
			put_down()
			if b == "RT": _drop_shred(p)
			elif not p.tip.is_empty(): _drop_slot(p)
			else: _drop_tray(p)


## Everything the D-pad can jump to from here.
func targets() -> Array:
	var out: Array = []
	if held is Piece:
		for o: Piece in _pieces(held.tip):
			if o.group != held.group: out.append(_spot(mouse + o.position - held.position))
		return out
	if held != null:
		if not held.kind in ["book", "open_book"]: out = [SLOT if not held.tip.is_empty() else TRAY, SHRED]
		for p: Vector2 in [Vector2(150, 270), Vector2(300, 270), Vector2(450, 270)]: out.append(_spot(p))
		return out
	if raised != null and tool == "pen" and not raised.tip.is_empty():
		for f: String in _big.fields: out.append(Rect2(_big.position + _big.fields[f].position * 2.0, _big.fields[f].size * 2.0))
		return out
	for z: Dictionary in registry.zones:
		if z.on and z.id != "bar" and not covers(z.rect.get_center()): out.append(z.rect)
	for n: Node2D in items.get_children():
		if n.has_meta("gone"): continue
		if n is Paper and n.kind == "open_book":
			for f: String in n.fields:
				if f.begins_with("tab."): out.append(Rect2(n.position + n.fields[f].position, n.fields[f].size))
		if n is Paper and n.kind == "memo" and tool in REACH: out.append(_spot(n.position + (Vector2(122, 148) if tool == "torch" else Vector2(50, 155))))
		var seen := _visible_bit(n)
		if seen.x >= 0.0: out.append(_spot(seen))
	for t: String in HOMES:
		if has_tool(t): out.append(HOMES[t].intersection(Rect2(0, 0, 640, 344)))
	if item_at(FAX.get_center()) == null: out.append(FAX.grow(-20))
	return out.filter(func(r: Rect2) -> bool: return not _big_has(r.get_center()))


func _spot(p: Vector2) -> Rect2:
	return Rect2(p - Vector2(4, 4), Vector2(8, 8))


## A place to take hold of a paper that other papers do not cover.
func _visible_bit(n: Node2D) -> Vector2:
	for k: Vector2 in [Vector2(0.5, 0.5), Vector2(0.5, 0.2), Vector2(0.5, 0.8), Vector2(0.2, 0.5), Vector2(0.8, 0.5), Vector2(0.12, 0.12), Vector2(0.88, 0.12), Vector2(0.12, 0.88), Vector2(0.88, 0.88), Vector2(0.35, 0.35), Vector2(0.65, 0.35), Vector2(0.35, 0.65), Vector2(0.65, 0.65)]:
		var p: Vector2 = n.position + n.size * k
		if Rect2(2, 2, 636, 342).has_point(p) and item_at(p) == n: return p
	return View.AWAY


func prompts() -> Array:
	if leaving or tool in REACH and mouse.y > 290.0: return []      # keep the glass clear
	if held is Piece: return [["PAD", "FIND THE EDGE"], ["A", "LET GO TO JOIN"]]
	if held != null: return [["PAD", "TO THE SLOT OR SHREDDER"], ["A", "LET GO TO DROP"]]
	var out: Array = []
	if raised != null:
		var mine := not raised.tip.is_empty()
		if tool == "pen" and mine: out.append(["A", "CIRCLE THE LIE"])
		elif mine: out.append(["RB", "PEN"])
		if not raised.kind in ["book", "open_book"]:
			out.append(["LT", "TRADE ON IT %d%%" % roundi(Game.conviction(raised.tip) * 100) if mine else ("KEEP" if raised.kind == "note" else "TIDY AWAY")])
			out.append(["RT", _shred_label(raised.tip) if mine else "SHRED"])
		out.append(["B", "PUT DOWN"])
		return out
	var it := item_at(mouse)
	if it is Paper: out.append(["A", "OPEN" if it.kind == "book" else ("CHOOSE" if it.kind == "open_book" else "HOLD UP")])
	elif it is Piece: out.append(["A", "HOLD TO CARRY"])
	if Game.path == "syndicate" and open_tips().size() < 2 and not Game.queued().is_empty(): out.append(["X", "TAKE FAX"])
	out.append(["Y", "REGISTRY"])
	if registry.trade_ready and registry.hover != "trade": out.append(["VIEW", "TO TRADE"])
	if tool != "": out.append(["B", "PUT BACK"])
	if has_tool("pen"): out.append(["LB RB", "TOOLS"])
	return out


# ================================================================ packets
func _papers(t: Dictionary) -> Array:
	return items.get_children().filter(func(n: Node) -> bool: return n is Paper and n.tip.get("id", "") == t.id and not n.has_meta("gone"))


func _pieces(t: Dictionary) -> Array:
	return items.get_children().filter(func(n: Node) -> bool: return n is Piece and n.tip.id == t.id and not n.has_meta("gone"))


func open_tips() -> Array:
	return Game.tips.filter(func(t: Dictionary) -> bool: return t.status == "open")


func _pull() -> void:
	if Game.path == "straight": return
	if open_tips().size() >= 2:
		bubble.say("One desk. Finish what is on it first.", 3.0)
		return
	var t := Game.pull()
	if t.is_empty():
		if not Game.note.is_empty() and Game.note.status == "open" and not Game.note.has("out"): _deliver_note()
		else: bubble.say("That was the last one. When you're ready: TRADE.", 3.5)
		return
	ticking = true
	Game.spend(5)
	Sfx.play("fax", 0.7)
	if registry.visited.has(t.company): t.checks.registry = true
	var slot := open_tips().size() - 1
	var spots := {"fax": Vector2(236 + slot * 24, 184 + slot * 12), "memo": Vector2(378 + slot * 20, 182 + slot * 10), "sheet": Vector2(98 + slot * 16, 232)}
	for d: String in t.docs:
		if d == "memo" and t.torn:
			lay_torn(t, spots.memo)
			continue
		var p := Paper.make(d, t)
		_add(p, Vector2(495 - p.size.x / 2, 118))
		_slide(p, spots[d], 0.55 + 0.15 * t.docs.find(d))
		if d == "fax" and Opts.pad: send_hand = spots[d] + p.size / 2.0      # the next A holds it up


func lay_torn(t: Dictionary, at: Vector2) -> void:
	var ps := Piece.tear(t)
	var off := [Vector2(8, 14), Vector2(36, -4), Vector2(-20, 30), Vector2(26, 22)]
	ps.shuffle()
	for i in 4:
		_add(ps[i], Vector2(495, 120) - ps[i].center())
		_slide(ps[i], at + off[i] + Vector2(randi_range(-10, 10), randi_range(-6, 6)), 0.5 + i * 0.12)


func _deliver_note() -> void:
	Game.note.out = true
	Sfx.play("fax", 0.6)
	var p := Paper.make("note", {}, {"text": Game.note.text})
	_add(p, Vector2(430, 118))
	_slide(p, Vector2(300, 220), 0.6)
	bubble.say("Wait. That one was not for you. Shred it. Now.", 6.0, "bad")


func _slide(n: Node2D, to: Vector2, secs: float) -> void:
	var tw := create_tween()
	tw.tween_property(n, "position", to.round(), secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	n.set_meta("slide", tw)


## A hand on a paper that is still sliding stops it.
func _catch(n: Node2D) -> void:
	if n.has_meta("slide"):
		n.get_meta("slide").kill()
		n.remove_meta("slide")


func _snap(it: Piece) -> void:
	for o: Piece in _pieces(it.tip):
		if o.group != it.group and o.position.distance_to(it.position) < (14.0 if Opts.leans() else 9.0):
			var from := it.group
			for p: Piece in _pieces(it.tip):
				if p.group == from:
					p.position = o.position
					p.group = o.group
			Sfx.play("snap", 1.0, 1.0 + randf() * 0.2)
	var ps := _pieces(it.tip)
	if ps.all(func(p: Piece) -> bool: return p.group == ps[0].group):
		var at: Vector2 = ps[0].position
		for p: Piece in ps:
			p.set_meta("gone", true)
			p.queue_free()
		_add(Paper.make("memo", it.tip), at)
		Sfx.play("tear", 0.5, 1.6)
		bubble.say("Good as new. Now read it.", 2.5)


func _drop_slot(p: Paper) -> void:
	if p.tip.is_empty():
		_bounce(p, "THE MACHINE ONLY EATS TIPS.")
		return
	var t := p.tip
	Game.feed(t)
	Sfx.play("feed")
	_consume(t, p, "slot")
	step = maxi(step, 60)
	if int(t.due) > Game.day: bubble.say("%s is in the book. It opens on %s." % [t.fax.ticker, Cal.short(t.due)], 4.0)
	elif not Opts.hints or Game.day > 1: bubble.say("%s is live. Conviction %d%%." % [t.fax.ticker, roundi(t.odds * 100)], 3.0)


func _drop_shred(p: Paper) -> void:
	Sfx.play("shred", 0.8)
	if p.tip.is_empty():
		if p.kind == "note":
			Game.file_note(false)
			bubble.say("Good. You read nothing.", 3.0, "good")
		if p.kind in ["book", "open_book"]:
			_bounce(p, "NOT THE RULEBOOK.")
			return
		_into_shredder(p)
		return
	var t := p.tip
	var res := Game.shred(t, _mark_on(t))
	_consume(t, p, "shred")
	bubble.say(res.text, 4.5, "good" if res.get("proven", false) else ("info" if res.ok else "bad"))
	if res.get("proven", false):
		get_tree().create_timer(0.9).timeout.connect(Sfx.play.bind("cash"))
		_pay_pop = 2.6
		_pay_text = "+" + Cal.money(res.pay)
	elif not res.ok: Sfx.play("beep_err", 0.8)


func _drop_tray(p: Paper) -> void:
	if p.kind in ["book", "open_book"]:
		_bounce(p, "")
		return
	if not p.tip.is_empty():
		_bounce(p, "DECIDE: SHREDDER OR MACHINE.")
		return
	if p.kind == "note":
		Game.file_note(true)
		bubble.say("...", 1.5)
	Sfx.play("drawer", 0.8)
	p.set_meta("gone", true)
	var tw := create_tween()
	tw.tween_property(p, "position", Vector2(600 - p.size.x * 0.12, 300), 0.18)
	tw.parallel().tween_property(p, "scale", Vector2(0.24, 0.24), 0.18)
	tw.tween_property(p, "modulate:a", 0.0, 0.2)
	tw.tween_callback(p.queue_free)


func _bounce(p: Paper, why: String) -> void:
	if why != "": bubble.say(why, 2.5)
	Sfx.play("beep_err", 0.5)
	_slide(p, Vector2(clampf(p.position.x, 110, 410), 196), 0.25)


## The chosen sheet goes into the machine; the rest of its packet follows.
func _consume(t: Dictionary, lead: Paper, where: String) -> void:
	for p: Paper in _papers(t):
		p.set_meta("gone", true)
		if p == lead: continue
		var tw := create_tween()
		tw.tween_property(p, "position", lead.position + Vector2(0, 20), 0.22)
		tw.parallel().tween_property(p, "modulate:a", 0.0, 0.25)
		tw.tween_callback(p.queue_free)
	for p: Piece in _pieces(t):
		p.set_meta("gone", true)
		p.queue_free()
	lead.remove_meta("gone")
	if where == "shred": _into_shredder(lead)
	else:
		lead.set_meta("gone", true)
		var s := Db.rect("slot")
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.position = Vector2(0, s.get_center().y)
		clip.size = Vector2(640, 360 - s.get_center().y)
		add_child(clip)
		move_child(clip, items.get_index())
		items.remove_child(lead)
		clip.add_child(lead)
		lead.position = Vector2(s.get_center().x - lead.size.x / 2, 0)
		var tw := create_tween()
		tw.tween_property(lead, "position:y", -lead.size.y - 4, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(clip.queue_free)


func _into_shredder(p: Paper) -> void:
	p.set_meta("gone", true)
	var s := Db.rect("shredslot")
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.size = Vector2(640, s.get_center().y)
	add_child(clip)
	move_child(clip, items.get_index())
	items.remove_child(p)
	clip.add_child(p)
	var k := minf(1.0, 54.0 / p.size.x)
	p.scale = Vector2(k, k)
	p.position = Vector2(s.get_center().x - p.size.x * k / 2, s.get_center().y - p.size.y * k * 0.9)
	var tw := create_tween()
	tw.tween_property(p, "position:y", s.get_center().y + 2, 0.9)
	tw.tween_callback(clip.queue_free)
	for i in 22:
		_strips.append({"p": Vector2(s.position.x + 6 + randf() * 44, 268 + randf() * 6), "v": Vector2(randf_range(-9, 9), randf_range(4, 26)), "t": -randf() * 0.8, "h": randi_range(5, 11)})


# ================================================================ checks
func _on_lookup(cid: String) -> void:
	if not registry.visited.has(cid) and ticking: Game.spend(Game.registry_cost())
	for t: Dictionary in open_tips():
		if t.company == cid: t.checks.registry = true


func _on_officers(cid: String) -> void:
	for t: Dictionary in open_tips():
		if t.company == cid: t.checks.officer = true


func _scan(dt: float) -> void:
	var it := item_at(aim)
	var on := false
	if it is Paper and it.kind == "memo":
		var f := "memo.mark" if tool == "torch" else "memo.micro"
		var check := "uv" if tool == "torch" else "micro"
		var r := Rect2(102, 128, 40, 40) if tool == "torch" else Rect2(8, 154, 90, 3)
		if f != "" and r.grow(12).has_point(aim - it.position):
			on = true
			_seen += dt
			if _seen > 0.12 and not it.tip.checks[check]:
				it.tip.checks[check] = true
				Game.spend(3)
	if not on: _seen = 0.0


func _on_clock(m: int) -> void:
	_clock_pop = 1.6
	_clock_pop_text = "+%d min" % m
	Sfx.play("tick", 0.8)


func _on_trade() -> void:
	var waiting: int = open_tips().size() + Game.queued().size()
	if waiting > 0 and confirm <= 0.0:
		confirm = 6.0
		bubble.say("%d tip%s still unread. Press TRADE again to leave %s." % [waiting, "" if waiting == 1 else "s", "it" if waiting == 1 else "them"], 5.0)
		return
	leave()


func leave() -> void:
	if leaving: return
	leaving = true
	registry.active = false
	Sfx.play("bell_open", 0.7)
	finished.emit()


# ================================================================ every frame
func _process(dt: float) -> void:
	if not visible: return
	dt = minf(dt, 0.25)      # see View
	_since_touch += dt
	_up_for += dt
	if raised != null:
		if not is_instance_valid(raised) or raised.has_meta("gone"): put_down()
		else:
			var at := _big.position
			_big.ghost_of(raised)
			_big.position = at
			_big.visible = true
			var marking: bool = Opts.pad and tool == "pen" and not raised.tip.is_empty()
			_big.hot = _big.field_near((mouse - at) / 2.0, 7.0) if marking and _big_has(mouse) else ""
			_big.refresh()
			if marking and _sent != raised and not _big.fields.is_empty() and held == null:
				_sent = raised
				var spots := targets()
				spots.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.get_center().distance_to(mouse) < b.get_center().distance_to(mouse))
				send_hand = spots[0].get_center()
			elif not marking: _sent = null
	else: _sent = null
	confirm = maxf(0.0, confirm - dt)
	_clock_pop = maxf(0.0, _clock_pop - dt)
	_pay_pop = maxf(0.0, _pay_pop - dt)
	if _marked != null:
		if is_instance_valid(_marked) and _marked.ink < 1.0: _marked.ink = minf(1.0, _marked.ink + dt / 0.35)
		else: _marked = null
	if ticking and not leaving:
		Game.time = minf(Game.BELL, Game.time + dt * Opts.CLOCK_RATE[Opts.clock])
		if Game.time >= Game.BELL - 15 and not _warned:
			_warned = true
			bubble.say("Fifteen minutes to the bell. Anything unread is lost.", 4.0, "bad")
		if Game.time >= Game.BELL: leave()
	room.clock = Game.time
	registry.trade_ready = Game.queued().is_empty() and open_tips().is_empty()
	# the phone rings while paper is waiting
	if not leaving and Game.path == "syndicate":
		_ring -= dt
		if _ring <= 0.0 and open_tips().is_empty() and not Game.queued().is_empty():
			_ring = 7.0
			Sfx.play("scanner", 0.25, 1.4)
	if tool in REACH and not carrying(): _scan(dt)
	_sync_lens()
	for n: Node in items.get_children():
		if n is Paper:
			n.modulate = room.tint()
			n.hot = n.field_at(mouse - n.position) if tool == "pen" and not Opts.leans() and not carrying() and n == item_at(mouse) and not n.tip.is_empty() else ""
			n.refresh()
		elif n is Piece: n.modulate = room.tint()
	for s: Dictionary in _strips:
		s.t += dt
		if s.t > 0.0 and s.p.y < 300: s.p += s.v * dt
	if Opts.hints and not leaving: _teach()
	_under.queue_redraw()
	_over.queue_redraw()


func _sync_lens() -> void:
	_lens.visible = tool in REACH and not carrying()
	if not _lens.visible: return
	if _lens_for != tool:      # setting the polygon re-triangulates it, so only when it changes
		_lens_for = tool
		var pts := PackedVector2Array()
		for i in 28: pts.append(Vector2(cos(i * TAU / 28), sin(i * TAU / 28)) * float(REACH[tool]))
		_lens.polygon = pts
	_lens.position = aim.round()
	var c := Color("150638") if tool == "torch" else Color("1b3a32")
	if _lens.color != c: _lens.color = c
	var src: Array = items.get_children().filter(func(n: Node) -> bool: return n is Paper and not n.has_meta("gone"))
	while _ghosts.get_child_count() < src.size(): _ghosts.add_child(Paper.new())
	var z := 1.0 if tool == "torch" else 3.0
	_ghosts.scale = Vector2(z, z)
	_ghosts.position = -_lens.position * z
	for i in _ghosts.get_child_count():
		var g: Paper = _ghosts.get_child(i)
		g.visible = i < src.size()
		if not g.visible: continue
		g.ghost_of(src[i])
		g.mode = Paper.UV if tool == "torch" else Paper.LOUPE
		g.refresh()


func _paint_under() -> void:
	var u := _under
	var t := room.tint()
	# phone
	u.draw_set_transform(Vector2(302, 187), -PI / 2.0)
	u.draw_rect(Rect2(3, 3, 24, 56), Color(0, 0, 0, 0.35))
	u.draw_texture(Px.tex("prop_phone"), Vector2.ZERO, t)
	u.draw_set_transform(Vector2.ZERO)
	# tools at home
	for n: String in ["loupe", "torch", "pen"]:
		if not has_tool(n): continue
		var h: Rect2 = HOMES[n]
		if tool == n or (n == "pen" and Opts.touch and (_drawing() or _marked != null)): continue
		u.draw_texture(Px.tex("prop_" + n), h.position + Vector2(2, 3), Color(0, 0, 0, 0.4))
		u.draw_texture(Px.tex("prop_" + n), h.position, t)
	for s: Dictionary in _strips:
		if s.t > 0.0: u.draw_rect(Rect2(s.p.round(), Vector2(2, s.h)), Color("d9d2be") * t)
	# waiting faxes poke out of the machine
	var q := Game.queued().size() if Game.path == "syndicate" else 0
	if Game.path == "syndicate" and q == 0 and Game.note.get("status", "") == "open" and not Game.note.has("out"): q = 1
	for i in q: u.draw_rect(Rect2(466 + i * 2, 124 - i * 3, 58, 8 + i), Color("e8e4d6").darkened(0.06 * i) * t)
	if q > 0 and fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.2:
		u.draw_rect(Rect2(520, 163, 14, 4), Px.AMBER)
		u.draw_rect(Rect2(518, 161, 18, 8), Color(Px.AMBER, 0.2))


func _paint_over() -> void:
	var o := _over
	if _drawing(): Px.pen(o, _stroke, Px.RED, 3)
	if tool == "pen" or Opts.touch: _paint_pen(o)
	if tool in REACH and not carrying():
		var at := {"torch": Vector2(-12, 30), "loupe": Vector2(-28, -27)}[tool] as Vector2
		if tool == "torch":
			o.draw_arc(aim.round(), 30, 0, TAU, 40, Color("a071ff"), 1.0)
			o.draw_arc(aim.round(), 32, 0, TAU, 40, Color(0.5, 0.3, 1, 0.35), 1.0)
		if tool == "loupe": o.draw_line(aim + Vector2(-14, -9), aim + Vector2(-8, -15), Color(1, 1, 1, 0.35), 1.0)
		o.draw_texture(Px.tex("prop_" + tool), (aim + at).round(), room.tint())
	# where can this go?
	if held is Paper and moved:
		var isn: bool = held.tip.is_empty()
		if not isn: _target(SLOT, "TRADE ON IT  %d%%" % roundi(Game.conviction(held.tip) * 100), Px.CRT)
		if not held.kind in ["book", "open_book"]: _target(SHRED, "SHRED" if isn else _shred_label(held.tip), Px.HOT)
		if isn and not held.kind in ["book", "open_book"]: _target(TRAY, "KEEP" if held.kind == "note" else "TIDY AWAY", Px.AMBER)
	elif held == null and raised == null and item_at(mouse) == null and (not Opts.touch or _since_touch < 1.6): _tooltip()
	_touch_labels(o)
	if _pay_pop > 0.0: Px.text(o, "fix8x13b", Vector2(SHRED.get_center().x, SHRED.position.y - 34 + _pay_pop * 10.0), _pay_text, Color(Px.CRT, minf(1.0, _pay_pop)), 1)
	if _clock_pop > 0.0:
		var c := Db.rect("clockface").get_center()
		o.draw_rect(Rect2(c + Vector2(-20, 23), Vector2(40, 11)), Color(0, 0, 0, 0.8 * minf(1.0, _clock_pop)))
		Px.text(o, "fix5x8", c + Vector2(0, 24), _clock_pop_text, Color(Px.AMBER, minf(1.0, _clock_pop)), 1)


## What a right click and a hovering mouse would otherwise tell you.
func _touch_labels(o: Node2D) -> void:
	if not Opts.touch: return
	if tool in REACH:
		var h: Rect2 = HOMES[tool].grow(2)
		for i in 2: Px.dash(o, Vector2(h.position.x, h.position.y + i * (h.size.y - 1)), h.size.x, Px.AMBER)
		var y := {"torch": h.position.y - 12, "loupe": h.position.y - 4}[tool] as float
		o.draw_rect(Rect2(2, y, 48, 11), Color(0, 0, 0, 0.8))
		Px.text(o, "fix5x8", Vector2(6, y + 1), "PUT BACK", Px.AMBER)
	if raised != null:
		var b := _down_key()
		o.draw_rect(b, Color(0, 0, 0, 0.82))
		Px.frame(o, b, Px.AMBER)
		Px.text(o, "fix6x10", Vector2(b.get_center().x, b.position.y + 12), "PUT DOWN", Px.AMBER, 1)


func _drawing() -> bool:
	return _on_big and moved and can_mark() and _stroke.size() > 1


## Under a mouse or a gamepad the pen is the hand. For a finger it stays in the tray, and comes when it is wanted.
func _paint_pen(o: Node2D) -> void:
	var tip := aim
	if Opts.touch:
		if _drawing(): tip = mouse
		elif _marked != null and is_instance_valid(_marked) and _marked.fields.has(_marked.circled):
			var line := _marked.ring(_marked.fields[_marked.circled])
			tip = line[clampi(int(line.size() * _marked.ink), 0, line.size() - 1)]
			tip = _big.position + tip * 2.0 if raised == _marked else _marked.position + tip
		else: return
	elif carrying(): return
	o.draw_texture(Px.tex("prop_pen"), (tip + Vector2(-7, 0)).round(), room.tint())


## Says what the circle is worth, but not whether it is right.
func _shred_label(t: Dictionary) -> String:
	return "SHRED: NOTHING CIRCLED, $0" if _mark_on(t) == "" else "SHRED: %s IF YOU ARE RIGHT" % Cal.money(Game.bounty(t))


func _target(r: Rect2, label: String, c: Color) -> void:
	var on := r.has_point(mouse)
	var k := r.grow(-3)
	for a: Vector2 in [k.position, Vector2(k.end.x, k.position.y), k.end, Vector2(k.position.x, k.end.y)]:
		var sx := 1.0 if a.x == k.position.x else -1.0
		var sy := 1.0 if a.y == k.position.y else -1.0
		_over.draw_rect(Rect2(a, Vector2(9 * sx, 1)).abs(), c)
		_over.draw_rect(Rect2(a, Vector2(1, 9 * sy)).abs(), c)
	if on: _over.draw_rect(k, Color(c, 0.16))
	var w := Px.width("fix5x8", label) + 8
	var x := clampf(r.get_center().x - w / 2.0, 2, 638 - w)
	_over.draw_rect(Rect2(x, r.position.y - 9, w, 11), Color(0, 0, 0, 0.8))
	Px.text(_over, "fix5x8", Vector2(x + 4, r.position.y - 8), label, c)


func _tooltip() -> void:
	var tips := [
		[FAX, "FAX: %d WAITING" % Game.queued().size() if Game.path == "syndicate" else "FAX: UNPLUGGED"], [SHRED, "SHREDDER"], [TRAY, "FILE TRAY"], [SLOT, "DOCUMENT FEED"],
		[Rect2(238, 128, 68, 32), "SCANNER: %s (%d%%)" % [Heat.band(Game.heat), roundi(Game.heat)]], [Rect2(576, 8, 58, 58), "WHAT YOU OWE"],
		[Rect2(448, 44, 52, 44), "%s. BELL AT 09:30" % Cal.clock(Game.time)], [Rect2(236, 158, 66, 30), "BURNER PHONE. QUIET UNTIL TONIGHT"],
	]
	for t: String in HOMES:
		if has_tool(t) and tool != t: tips.append([HOMES[t], {"pen": "RED PEN: CIRCLE THE LIE", "torch": "UV LAMP", "loupe": "LOUPE"}[t]])
	if SLOT.has_point(mouse) and Db.rect("screen").has_point(mouse): return
	for i in range(tips.size() - 1, -1, -1):
		if tips[i][0].has_point(mouse):
			var w := Px.width("fix5x8", tips[i][1]) + 8
			var x := clampf(mouse.x - w / 2.0, 2, 638 - w)
			var y := mouse.y - 18 if mouse.y > 24 else mouse.y + 14
			_over.draw_rect(Rect2(x, y, w, 11), Color(0, 0, 0, 0.82))
			Px.text(_over, "fix5x8", Vector2(x + 4, y + 1), tips[i][1], Color("d8d2c2"))
			return


# ================================================================ teaching
## Day one is a conversation. Afterwards each new trick gets one line, once.
func _teach() -> void:
	if Game.path == "straight": return
	if Game.day == 1:
		_lesson()
		return
	var once := {3: "Every fax has a memo now. Do they agree?", 4: "Registry, OFFICERS page: that is how they really sign.", 8: "The purple lamp on your left. Hold it over a memo's bottom corner.",
		12: "Loupe, bottom left. Read the thin line under the signature.", 14: "Numbers attached. Add them up.", 16: ""}
	var k := "taught_%d" % Game.day
	if once.get(Game.day, "") != "" and not Game.flags.has(k) and not open_tips().is_empty():
		Game.flags[k] = true
		bubble.say(once[Game.day], 6.0)
	for t: Dictionary in open_tips():
		if t.torn and not Game.flags.has("taught_torn"):
			Game.flags.taught_torn = true
			bubble.say("Out of a bin, by the look of it. " + ("Hold A on a piece to carry it to the others." if Opts.pad else "Drag the pieces together."), 6.0)


func _lesson() -> void:
	var fake: Dictionary = Game.tips[0]
	var real: Dictionary = Game.tips[1]
	var co: Dictionary = Db.by_id[fake.company]
	if fake.status == "queued": bubble.hint("You picked up. Good. There is a fax for you. " + ("Press X to take it." if Opts.pad else "Take it."))
	elif fake.status == "open":
		var fx: Array = _papers(fake)
		var mark: String = fx[0].circled if not fx.is_empty() else ""
		if not fake.checks.registry: bubble.hint((("Never trust paper. Press A on the fax to hold it up, then Y, and find %s in the Registry." if Opts.pad else "Never trust paper. Tap the fax to hold it up, then find %s in the Registry on your screen.") if Opts.leans() else "Never trust paper. Find %s in the Registry on your screen.") % co.name)
		elif mark != "fax.ticker":
			if Opts.touch and raised != null: bubble.hint("Compare the tickers. Something is wrong with one. Tap it, or draw round it.")
			elif tool != "pen" and not Opts.touch: bubble.hint("Compare the tickers. Something is wrong. Take the red pen" + (": RB." if Opts.pad else " from the roll on your left."))
			elif not Opts.leans(): bubble.hint("Circle what is wrong with the fax. Just click on it.")
			elif raised == null: bubble.hint(Opts.tap(true) + (" on" if Opts.pad else "") + " the fax to hold it up.")
			else: bubble.hint("Now circle what is wrong with it. Go to the word and press A.")
		else: bubble.hint("There. A forgery. Now " + ("shred it: squeeze RT while you hold it up." if Opts.pad else "drag it to the shredder.") + " I pay for proof.")
	elif real.status == "queued": bubble.hint("That is the job. There is one more fax waiting.")
	elif real.status == "open":
		if not real.checks.registry: bubble.hint("Same again. Look the company up.")
		else: bubble.hint("Name and ticker match, so it is real. " + ("Hold the fax up and squeeze LT to trade on it." if Opts.pad else "Drag it into the slot under the screen to trade on it."))
	elif not leaving: bubble.hint("Done. Press TRADE on the screen when you are ready for the bell.")
