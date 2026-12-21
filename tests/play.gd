extends Node
## Plays the real game with real mouse events: no shortcuts into the model except to decide what to do.
## Every step asserts that the interface did what a player would expect.
## godot tests/play.tscn -- --windowed days=5 path=syndicate seed=7 shots=/tmp/x speed=4

var main: Node
var opt := {"days": "3", "path": "syndicate", "seed": "7", "shots": "", "speed": "4", "stake": "50", "until": "", "heat": "", "from": "", "share": "0.25", "lev": "2", "late": "", "rest": "999", "touch": "", "read": "1", "clock": "OFF", "cash": "", "act2": "", "notes": "", "owned": "", "debt": "", "end": "", "tour": "", "tear": ""}
var fails := 0
var steps := 0
var at := Vector2(320, 180)
var _n := 0
var _finger := false           # touch=1: is it on the glass?


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if "=" in a: opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if opt.shots != "": DirAccess.make_dir_recursive_absolute(opt.shots)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE))
	Engine.time_scale = float(opt.speed)
	Engine.max_fps = 0
	Opts.clock = opt.clock
	main = load("res://src/main.tscn").instantiate()
	add_child(main)
	await run()
	print("PLAY %s: %d steps, %d failed. day %d cash %s debt %s heat %.0f trust %.0f ending '%s'" % [opt.path, steps, fails, Game.day, Cal.money(Game.cash), Cal.money(Game.debt), Game.heat, Game.trust, Game.ending])
	get_tree().quit(1 if fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	steps += 1
	if not ok:
		fails += 1
		print("FAIL day %d: %s" % [Game.day, what])
		if fails >= 5:
			print("PLAY gave up after 5 failures")
			get_tree().quit(1)
			await get_tree().create_timer(9999.0).timeout
		await shot("FAIL")


# ---------------------------------------------------------------- hands
func frames(n := 1) -> void:
	for i in n: await get_tree().process_frame


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _send(ev: InputEventMouse) -> void:
	if opt.touch != "":
		ev.device = InputEvent.DEVICE_ID_EMULATION
		if DisplayServer.get_name() != "headless":      # a real finger on the window; Godot makes the mouse events itself
			var z := Vector2(get_window().size) / Vector2(640, 360)
			var f: InputEvent = InputEventScreenDrag.new() if ev is InputEventMouseMotion else InputEventScreenTouch.new()
			f.position = at * z
			if f is InputEventScreenTouch: f.pressed = ev.pressed
			Input.parse_input_event(f)
			return
	if DisplayServer.get_name() == "headless":      # no window to click in: hand it to the game's own viewport
		ev.position = at
		ev.global_position = at
		main.port.push_input(ev)
		return
	var k := Vector2(get_window().size) / Vector2(640, 360)
	ev.position = at * k
	ev.global_position = ev.position
	Input.parse_input_event(ev)


func move(p: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.relative = p - at
	at = p
	if opt.touch != "" and not _finger: return      # fingers do not hover
	_send(m)
	await frames(2)


func button(down: bool, b := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	_finger = down
	assert(opt.touch == "" or b == MOUSE_BUTTON_LEFT)
	_send(e)
	await frames(2)


## Put the tool in hand back: a right click, or a tap where it lives.
func empty_hand(home: Vector2) -> void:
	if opt.touch != "": await click(home)
	else:
		await button(true, MOUSE_BUTTON_RIGHT)
		await button(false, MOUSE_BUTTON_RIGHT)


## Bring a lens over a spot. With a finger that means finding where to put the finger.
func look_at_spot(p: Vector2) -> void:
	if opt.touch == "":
		await move(p)
		return
	var best := p
	for y in 360:
		var f := Vector2(0, y)
		f.x = p.x - Morning.lens_offset(f).x
		if absf(y + Morning.lens_offset(f).y - p.y) < absf(best.y + Morning.lens_offset(best).y - p.y) or best == p: best = f
	await check(Rect2(0, 0, 640, 360).has_point(best), "the finger that aims at %s is on the screen" % p)
	await drag(best + Vector2(30, -30), best)


func click(p: Vector2) -> void:
	await move(p)
	await button(true)
	await button(false)


func drag(a: Vector2, b: Vector2) -> void:
	await move(a)
	await button(true)
	for i in 5: await move(a.lerp(b, (i + 1) / 5.0))
	await button(false)


func type(s: String) -> void:
	for ch in s:
		var e := InputEventKey.new()
		e.keycode = OS.find_keycode_from_string(ch)
		e.unicode = ch.unicode_at(0)
		e.pressed = true
		Input.parse_input_event(e)
		await frames(1)
		e = e.duplicate()
		e.pressed = false
		Input.parse_input_event(e)
		await frames(1)


func press(id: String) -> bool:
	var v: View = main.stage if main.stage is View else main.stage.registry
	for i in 90:
		if v.zone_center(id).x >= 0.0: break
		await frames()
	var c := v.zone_center(id)
	await check(c.x >= 0.0, "no '%s' to click in %s" % [id, main.phase])
	if c.x < 0.0: return false
	await click(c)
	return true


func until(what: String, f: Callable, secs := 30.0) -> bool:
	var t := 0.0
	while not f.call():
		await frames()
		t += get_process_delta_time()
		if t > secs:
			await check(false, "waited too long for " + what)
			return false
	return true


func phase(p: String) -> bool:
	return await until("phase " + p, func() -> bool: return main.phase == p and not main._busy and main._fade < 0.05 and main.stage != null)


func shot(n: String) -> void:
	if opt.shots == "" or DisplayServer.get_name() == "headless": return
	_n += 1
	await frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_d%d_%s.png" % [opt.shots, _n, Game.day, n])


# ---------------------------------------------------------------- the game
func run() -> void:
	if opt.end != "":
		for e: String in Ending.ALL if opt.end == "all" else opt.end.split(","):
			Game.begin("straight" if e == "clean" else "syndicate", 7)
			Game.ending = e
			main.phase = ""
			await main.ending()
			await phase("ending")
			await wait(2.4)
			main.stage.typed = 9999.0
			await wait(0.3)
			await shot(e)
		await press("file")
		await wait(0.3)
		await shot("casefile")
		return
	await phase("title")
	await wait(1.6)
	await shot("title")
	await press("new")
	await phase("intro")
	await wait(5.0)
	await shot("crash")
	await press("close")
	await until("the letter", func() -> bool: return main.stage.step == 1, 40)
	await wait(9.0)
	await shot("letter")
	await press("next")
	await wait(0.4)
	main.stage.typed = 9999.0
	await wait(0.5)
	await shot("door")
	await press(opt.path)
	await phase("morning")
	Game.run_seed = int(opt.seed)
	if opt.from != "":
		Game.day = int(opt.from) - 1
		Game.next_day()
		main.morning()
		await wait(0.2)
		await phase("morning")
	if opt.heat != "": Game.heat = float(opt.heat)
	if opt.cash != "": Game.cash = float(opt.cash)
	if opt.debt != "": Game.debt = float(opt.debt)
	if opt.notes != "": Game.evidence = int(opt.notes)
	if opt.owned != "": Game.owned.append_array(Array(opt.owned.split(",")))
	if opt.act2 != "":
		Game.act = 2
		Game.debt = 0.0
		Game.flags.jury = int(opt.act2)
	for i in int(opt.days):
		await day()
		if Game.ending != "": break
	if Game.ending != "":
		await phase("ending")
		await wait(3.0)
		await shot("ending_early")
		main.stage.typed = 9999.0
		await wait(0.3)
		await shot("ending")
		await press("file")
		await wait(0.3)
		await shot("casefile")
		await press("title")
		await phase("title")


func day() -> void:
	print("day %d  cash %s  debt %s  heat %.0f  trust %.0f" % [Game.day, Cal.money(Game.cash), Cal.money(Game.debt), Game.heat, Game.trust])
	await phase("morning")
	var m: Morning = main.stage
	await wait(0.4)
	await shot("morning")
	if opt.clock != "OFF":
		# leave a packet open on the desk and let the bell ring
		await click(Vector2(500, 140))
		await wait(1.5)
		await move(m.open_tips()[0].docs.size() * Vector2.ONE + Vector2(300, 250))
		await button(true)
		await move(Vector2(330, 260))
		await until("the bell", func() -> bool: return main.phase == "terminal", 600)
		await button(false)
		await phase("terminal")
		await market()
		await phase("ledger")
		await ledger()
		await phase("night")
		await night()
		return
	if opt.tour != "": await tour(m)
	for k in int(opt.tear):
		var t: Dictionary = Game.tips[0].duplicate(true)
		t.merge({"id": "torn%d" % k, "torn": true}, true)
		m.lay_torn(t, Vector2(378 + (k % 2) * 20, 182 + (k % 2) * 10))
		await wait(1.0)
		await mend(m, t)
		for p: Paper in m._papers(t):
			p.set_meta("gone", true)
			p.queue_free()
		for p: Piece in m._pieces(t):
			print("  left: group %d at %s centre %s, under %s" % [p.group, p.position, p.position + p.center(), m.item_at(p.position + p.center())])
			p.set_meta("gone", true)
			p.queue_free()
	opt.tear = ""
	while not Game.queued().is_empty() and Game.time < Game.BELL - 12: await packet(m)
	if not is_instance_valid(m) or main.phase != "morning": return
	if Game.note.get("status", "") == "open":
		await click(Vector2(500, 140))
		await wait(0.8)
		await shot("note")
		for p: Paper in m.items.get_children().filter(func(n: Node) -> bool: return n is Paper and n.kind == "note"):
			await drag(p.position + Vector2(8, 8), Morning.TRAY.get_center())
			await check(Game.note.status == "kept", "the Broker's note went into the tray")
	await wait(0.5)
	await trade(m)


## The things a day does not strictly need: the book, the pause menu, leaving and coming back.
func tour(m: Morning) -> void:
	opt.tour = ""
	var courier: Paper = m.items.get_children().filter(func(n: Node) -> bool: return n is Paper and n.kind == "news")[0]
	var home := courier.position
	m._slide(courier, home + Vector2(-60, 0), 6.0)
	await wait(0.3)
	await drag(courier.position + Vector2(40, 60), courier.position + Vector2(40, 90))
	var dropped := courier.position
	await wait(6.0)
	await check(courier.position == dropped, "a paper caught mid-slide stays where it is put")
	await drag(courier.position + Vector2(40, 60), home + Vector2(40, 60))
	var book: Paper = m.items.get_children().filter(func(n: Node) -> bool: return n is Paper and n.kind == "book")[0]
	await click(book.position + Vector2(20, 40))
	await check(book.kind == "open_book", "the rule book opens")
	await wait(0.2)
	for tab: String in ["RULES", "CONTACTS", "MARKS"]:
		await click(book.position + book.fields["tab." + tab].get_center())
		await check(book.tab == tab, "turned to " + tab)
		await wait(0.1)
		await shot("book_" + tab)
	if book.fields.has("tab.TURN"): await click(book.position + book.fields["tab.TURN"].get_center())
	await click(book.position + book.fields["tab.SHUT"].get_center())
	await check(book.kind == "book", "the rule book shuts")
	if opt.touch != "":
		var r := m.registry
		await clear_screen(m)
		await drag(Vector2(90, 120), Vector2(92, 66))
		await wait(0.1)
		await check(r.top >= 5 and r.open_id == "" and not m.directory.visible, "a swipe scrolls the Registry (row %d) and opens nothing" % r.top)
		await drag(Vector2(90, 70), Vector2(90, 140))
		await wait(1.5)
		await check(r.top == 0, "and back up")
		await drag(Vector2(196, 60), Vector2(196, 128))
		await check(r.top > 10, "the scroll bar can be dragged")
		var note: Paper = m.items.get_children().filter(func(n: Node) -> bool: return n is Paper and n.kind == "news")[0]
		await click(note.position + Vector2(60, 70))
		await wait(0.2)
		await check(m.raised == note, "a tap holds the newspaper up")
		await shot("newspaper")
		await click(m._big.position + Vector2(100, 100))
		await check(m.raised == null, "a second tap puts it down")
		await click(PauseKey.AT.morning.get_center())
	else: await escape()
	await check(main.menu != null and get_tree().paused, "the game pauses")
	var before := Opts.clock
	await wait_real(0.1)
	await shot("paused")
	await press_in(main.menu, "clock")
	await check(Opts.clock != before, "the clock option changes")
	Opts.clock = before
	await press_in(main.menu, "back")
	await check(main.menu == null and not get_tree().paused, "and lets go again")


func escape() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)
	await frames(3)


func wait_real(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func press_in(v: View, id: String) -> void:
	await frames(3)
	await click(v.zone_center(id))


func trade(m: Morning) -> void:
	await clear_screen(m)
	await press("trade")
	if main.phase == "morning" and not m.leaving: await press("trade")
	await phase("terminal")
	await market()
	await phase("ledger")
	await ledger()
	if Game.ending != "": return
	await phase("night")
	await night()


## Push any paper off the monitor so it can be read.
func clear_screen(m: Morning) -> void:
	for i in 6:
		var over: Node2D = null
		for p in m.items.get_children():
			if p is Paper and not p.has_meta("gone") and p.rect().intersects(Db.rect("screen")): over = p
		if over == null: return
		await drag(over.position + Vector2(over.size.x - 12, over.size.y - 12), Vector2(500, 330))


func paper(m: Morning, t: Dictionary, kind: String) -> Paper:
	for p in m._papers(t):
		if p.kind == kind: return p
	return null


func front(m: Morning, p: Paper) -> void:
	# lift by a corner that is actually visible
	for c: Vector2 in [Vector2(6, 4), Vector2(p.size.x - 8, 4), Vector2(6, p.size.y - 8), Vector2(p.size.x - 8, p.size.y - 8), p.size / 2]:
		if m.item_at(p.position + c) == p:
			await drag(p.position + c, p.position + c + Vector2(0, 5))
			await drag(p.position + c, p.position + c - Vector2(0, 5))
			return


func packet(m: Morning) -> void:
	var before := Game.queued().size()
	await click(Vector2(500, 140))
	await wait(1.3)
	await check(Game.queued().size() == before - 1, "clicking the fax machine takes the next fax")
	var t: Dictionary = m.open_tips()[0] if not m.open_tips().is_empty() else {}
	if t.is_empty(): return
	if t.torn: await mend(m, t)
	await shot("packet")
	if opt.read == "1": await study(m, t)
	var flaw: String = t.flaw
	var fax := paper(m, t, "fax")
	if flaw != "":
		var good: Array = Tips.FLAW_FIELDS[flaw]
		var hit := false
		for field: String in good:
			var p := paper(m, t, field.get_slice(".", 0))
			if p == null or not p.fields.has(field): continue
			await front(m, p)
			await click(Vector2(55, 230))
			await check(m.tool == "pen", "picked up the red pen")
			await click(p.position + p.fields[field].get_center())
			if opt.touch != "":
				await wait(0.2)
				await check(m.raised == p, "a tap holds the %s up" % p.kind)
				await click(m._big.position + p.fields[field].get_center() * 2.0 + Vector2(3, 3))
				await wait(0.1)
				await shot("held_up")
			hit = p.circled == field
			await check(hit, "circled %s for %s, not %s" % [field, flaw, p.circled])
			await empty_hand(Vector2(55, 230))
			if opt.touch != "":
				await click(Vector2(m._big.position.x - 36, 344))
				await check(m.raised == null, "and put it down again")
			break
		await shot("circled_" + flaw)
		var cash := Game.cash
		await front(m, fax)
		await move(fax.position + Vector2(20, 100))
		await button(true)
		await move(Morning.SHRED.get_center() + Vector2(0, -40))
		await move(Morning.SHRED.get_center())
		await shot("over_shredder")
		await button(false)
		await wait(0.5)
		await shot("shredding")
		await check(t.status == "shredded", "dragged %s into the shredder" % t.id)
		if hit: await check(Game.cash > cash, "bounty paid for proving %s" % flaw)
	else:
		await front(m, fax)
		await move(fax.position + Vector2(20, 100))
		await button(true)
		await move(Vector2(120, 200))
		await move(Vector2(100, 182))
		await shot("over_slot")
		await button(false)
		await check(t.status == "fed", "dragged %s into the machine" % t.id)
		await wait(1.0)


func mend(m: Morning, t: Dictionary) -> void:
	await shot("torn")
	for k in 12:
		var ps := m._pieces(t)
		if ps.is_empty(): break
		var a: Piece = ps[0]
		var other: Piece = null
		for p: Piece in ps:
			if p.group != a.group: other = p
		if other == null: break
		var from := Vector2.ZERO
		for i in 200:
			var spread := 24.0 if i < 40 else 90.0
			var c := other.position + other.center() + Vector2(randf_range(-spread, spread), randf_range(-spread, spread))
			if Rect2(2, 2, 636, 356).has_point(c) and m.item_at(c) == other:
				from = c
				break
		if from == Vector2.ZERO:      # buried: move whatever is on top of it
			var c := (other.position + other.center()).clamp(Vector2(4, 4), Vector2(636, 356))
			await drag(c, c + Vector2(-70, -20))
			continue
		await drag(from, from + a.position - other.position)
	await check(paper(m, t, "memo") != null, "mended the torn memo of %s" % t.id)
	await wait(0.3)


## Look things up the way a careful player would.
func study(m: Morning, t: Dictionary) -> void:
	var r: Registry = m.registry
	await clear_screen(m)
	if r.open_id != "" and opt.touch == "": await press("back")
	if r.open_id != t.company:
		if opt.touch != "":
			await press("find" if r.open_id == "" else "back")
			await check(m.directory.visible, "tapping the list brings it up close")
			await wait(0.1)
			await shot("directory")
			await press_in(m.directory, "co:" + t.company)
		else:
			await type(String(t.company).left(3))
			await press("co:" + t.company)
	await check(t.checks.registry, "looked %s up" % t.company)
	await shot("registry")
	var memo := paper(m, t, "memo")
	if memo == null: return
	if Db.rule_active("OFFICER", Game.day):
		await press("tab:OFFICERS")
		await check(t.checks.officer, "opened the officers page")
		await shot("officers")
	await front(m, memo)
	if m.has_tool("torch"):
		await click(Vector2(26, 240))
		await look_at_spot(memo.position + Vector2(122, 148))
		await wait(0.4)
		await shot("uv")
		await check(t.checks.uv, "held the lamp over the memo")
		await empty_hand(Vector2(26, 240))
		await check(m.tool == "", "put the lamp back")
	if m.has_tool("loupe"):
		await click(Vector2(36, 306))
		await look_at_spot(memo.position + Vector2(50, 155))
		await wait(0.4)
		await shot("loupe")
		await check(t.checks.micro, "read the microprint")
		await empty_hand(Vector2(36, 306))
		await check(m.tool == "", "put the loupe back")


func market() -> void:
	var v: Terminal = main.stage
	await wait(2.0)
	await shot("floor")
	var plans: Array = v.tips.values() if Game.heat <= float(opt.rest) else []      # too hot: sit this one out
	plans.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.window[0] < b.window[0])
	if Game.path == "straight":
		for h: Dictionary in Game.paper:
			await press("co:" + h.c)
			await press("long" if h.d > 0 else "short")
			await press("fr:0.25")
			await press("exec")
			await check(v.m.positions.has(h.c), "opened %s on the paper" % h.c)
		await shot("positions")
	await press("sp:1")
	for t: Dictionary in plans:
		if v.m.stocks[t.company].event.fired: continue
		await until("the window", func() -> bool: return v.m.minute >= t.window[0] - 35, 60)
		await press("co:" + t.company)
		await press("fr:%.2f" % (float(opt.stake) / 100.0))
		var lev := minf(float(opt.lev), Game.max_leverage())
		if lev >= 2.0: await press("lv:%d" % int(lev))
		if v.m.stocks[t.company].event.fired: continue
		await press("exec")
		await check(v.m.positions.has(t.company), "opened %s" % t.company)
		await shot("open")
		await until("news", func() -> bool: return v.m.stocks[t.company].event.fired, 60)
		await wait(1.2)
		await shot("news")
		await until("the run", func() -> bool: return v.m.minute >= int(v.m.stocks[t.company].event.at) + 16 or not v.m.positions.has(t.company), 30)
		if v.m.positions.has(t.company):
			await press("exec")
			await check(not v.m.positions.has(t.company), "closed %s" % t.company)
		await wait(0.9)
		await shot("result")
	await press("sp:2")
	await until("the close", func() -> bool: return v.m.over(), 40)
	await wait(1.6)
	await shot("closed")
	await press("done")


func ledger() -> void:
	var v: Ledger = main.stage
	await wait(1.0)
	await click(Vector2(20, 20))
	await wait(1.0)
	await shot("ledger")
	if opt.late != "":       # keep the money working and settle at the end, as the simulated players do
		if Game.debt > 0.0 and (v.after_bills() > Game.debt + 30000.0 or Game.day >= Game.deadline - 1): await press("sh:1.00")
	elif Game.debt > 0.0 and v.after_bills() > 40000.0: await press("sh:%.2f" % float(opt.share))
	await wait(0.3)
	await shot("before_signing")
	await press("sign")
	await wait(1.0)
	await shot("signed")
	await until("signature", func() -> bool: return main.phase != "ledger", 20)


func night() -> void:
	var v: Night = main.stage
	await wait(1.0)
	var guard := 0
	while v.page == "phone" and guard < 20:
		guard += 1
		await wait(0.4)
		v.typed = 9999.0
		await frames(3)
		await shot("phone")
		if v.waiting():
			var c: Array = v.msgs[v.at].choices
			var pick: String = c[0].id
			if v.msgs[v.at].id == "wire" and opt.until != "whistleblower": pick = "no"
			if v.msgs[v.at].id == "tempt": pick = "no"
			if v.msgs[v.at].id == "act2" and opt.until == "quiet": pick = "leave"
			await press("ans:" + pick)
			if Game.ending != "": return
		else: await press("next")
	await wait(0.4)
	await shot("classifieds")
	for id: String in ["margin", "alarm", "modem", "wire", "gumshoe", "vanya", "scrambler"]:
		if Game.can_buy(Db.upgrade[id]) == "" and Game.cash - Db.upgrade[id].cost > 27000.0:
			await press("buy:" + id)
			await check(id in Game.owned, "bought " + id)
			break
	await wait(0.5)
	var d := Game.day
	await press("sleep")
	await until("tomorrow", func() -> bool: return Game.day == d + 1 or Game.ending != "", 20)
	if Game.ending == "": await check(Game.has_save(), "saved overnight")
	if opt.has("resume") and Game.day == 2:
		# walk out on day two and come back to it
		await phase("morning")
		var was := [Game.cash, Game.debt, Game.tips.map(func(t: Dictionary) -> String: return t.id + t.company)]
		if opt.touch != "": await click(PauseKey.AT.morning.get_center())
		else: await escape()
		await press_in(main.menu, "quit")
		await press_in(main.menu, "quit")
		await phase("title")
		await wait(1.4)
		await shot("title_continue")
		await press("continue")
		await phase("morning")
		await check(Game.day == 2 and was == [Game.cash, Game.debt, Game.tips.map(func(t: Dictionary) -> String: return t.id + t.company)], "continue brings back the same morning")
