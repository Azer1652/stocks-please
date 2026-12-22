class_name Terminal
extends View
## Phase two: the exchange, live. One trading day passes in about a minute and a quarter.
## News lands inside the window your homework bought you; when to get in and out is your problem.

signal finished

const CHART := Rect2(146, 24, 326, 198)
const PLOT := Rect2(150, 40, 284, 176)
const STRIP := Rect2(146, 226, 326, 84)
const LIST := Rect2(4, 24, 138, 286)
const TICKET := Rect2(476, 24, 160, 286)
const TAPE := Rect2(4, 314, 632, 42)
const KEY := Vector2(490, 263)
const SPEEDS := [["1", 5.0], ["2", 14.0], ["3", 90.0]]
const LEVS := [1.0, 2.0, 5.0, 10.0]

var m: Market
var tips := {}                 # ticker -> tip
var order: Array = []          # tickers, insider first
var sel := ""
var side := 1
var frac := 0.25
var lev := 1.0
var speed := 0
var acc := 0.0
var warm := 0.0                # boot sequence
var slow := 0.0                # seconds of slow motion left after news
var log_lines: Array = []      # [{t, col, at}]
var banner := {}               # {text, dir, life}
var result := {}               # {pnl, life, forced}
var lo := 0.0
var hi := 1.0
var eq_shown := 0.0
var closed_for := 0.0
var _was := 0.0
var _tut := 0
var _dread := 0.0


func _ready() -> void:
	m = Game.open_market()
	m.news.connect(_on_news)
	m.closed.connect(_on_closed)
	m.margin_call.connect(_on_margin)
	for t: Dictionary in Game.unlocked(): tips[t.company] = t
	var ids: Array = m.stocks.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		if tips.has(a) != tips.has(b): return tips.has(a)
		return a < b)
	order = ids
	_select(order[0])
	eq_shown = m.equity()
	lev = 1.0
	_log("CONNECTED. THE FLOOR OPENS AT 09:30.", Px.CRT_DIM)
	for h: Dictionary in Game.paper: _log("COURIER: " + String(h.t).to_upper(), Px.CRT_DIM)
	Sfx.play("ram", 0.5)


func _select(id: String) -> void:
	sel = id
	lo = 0.0
	hi = 0.0
	if tips.has(id): side = int(tips[id].fax.action)
	elif side == -1 and not Game.can_short(): side = 1


func tip() -> Dictionary:
	return tips.get(sel, {})


func pos() -> Dictionary:
	return m.positions.get(sel, {})


func public_left() -> int:
	var used := m.done.filter(func(p: Dictionary) -> bool: return not p.insider).size()
	for id: String in m.positions:
		if not m.positions[id].insider: used += 1
	return Game.public_trades_left(m.equity()) - used


func stake() -> float:
	return floorf(m.cash * frac)


## Why the big key will not go down; "" when it will.
func blocked() -> String:
	if m.over(): return "CLOSED"
	if not pos().is_empty(): return ""
	if side == -1 and not Game.can_short(): return "NO SHORTING YET"
	if tip().is_empty() and public_left() <= 0: return "DAY-TRADE LIMIT"
	if stake() < 50.0: return "NO FUNDS"
	return ""


# ================================================================ running
func tick(dt: float) -> void:
	if warm < 1.8:
		var b := warm
		warm += dt
		if b < 1.5 and warm >= 1.5:
			Sfx.play("bell_open")
			_log("THE BELL. GOOD MORNING.", Px.CRT)
		return
	slow = maxf(0.0, slow - dt)
	if not banner.is_empty():
		banner.life -= dt
		if banner.life <= 0.0: banner = {}
	if not result.is_empty():
		result.life -= dt
		if result.life <= 0.0: result = {}
	if m.over():
		closed_for += dt
	else:
		var rate: float = SPEEDS[speed][1]
		if slow > 0.0: rate = minf(rate, 4.0)
		acc += dt * rate
		var n := 0
		while acc >= 1.0 and n < 12 and not m.over():
			acc -= 1.0
			n += 1
			_step()
			if slow > 0.0: acc = minf(acc, 1.0)
	eq_shown = lerpf(eq_shown, m.equity(), 1.0 - exp(-dt * 9.0))
	var p := pos()
	var mood := 0.0
	if not p.is_empty(): mood = clampf(m.pnl(p) / p.stake * 1.6, -0.6, 0.6)
	if not result.is_empty(): mood = signf(result.pnl) * minf(1.0, result.life)
	Fx.mood(lerpf(Fx.glow, mood, 1.0 - exp(-dt * 6.0)))
	_scale(dt)
	_dread_tick(dt)


func _step() -> void:
	m.step()
	var s: Dictionary = m.stocks[sel]
	var h: PackedFloat32Array = s.hist
	var d := h[-1] / h[-2] - 1.0
	if speed < 2:
		if not pos().is_empty() or slow > 0.0:
			var loud := clampf(absf(d) * 60.0, 0.12, 0.9)
			Sfx.play("tick_up" if d >= 0.0 else "tick_down", loud, clampf(1.0 + (s.price / s.open - 1.0) * 1.6, 0.6, 1.8))
		else: Sfx.play("tick", 0.10)
	if m.over():
		Sfx.play("bell_close")
		banner = {}
		_log("16:00. THE FLOOR IS CLOSED.", Px.CRT)


## A heartbeat that quickens as the clock nears a window you are exposed to.
func _dread_tick(dt: float) -> void:
	if m.over() or speed == 2: return
	var near := 0.0
	for id: String in m.positions:
		if not tips.has(id) or m.stocks[id].event.get("fired", true): continue
		var w: Array = tips[id].window
		if m.minute >= w[0] - 15: near = maxf(near, inverse_lerp(w[0] - 15, w[1], m.minute))
	if near <= 0.0: return
	_dread -= dt
	if _dread <= 0.0:
		_dread = lerpf(0.9, 0.28, clampf(near, 0.0, 1.0))
		Sfx.play("reel", 0.35 + near * 0.4, 0.8 + near * 0.5)


func _scale(dt: float) -> void:
	var s: Dictionary = m.stocks[sel]
	var h: PackedFloat32Array = s.hist
	var a := INF
	var b := -INF
	for v in h:
		a = minf(a, v)
		b = maxf(b, v)
	var p := pos()
	if not p.is_empty():
		a = minf(a, p.entry)
		b = maxf(b, p.entry)
	var mid := (a + b) / 2.0
	var half := maxf((b - a) / 2.0 * 1.18, mid * 0.016)
	if hi <= 0.0:
		lo = mid - half
		hi = mid + half
	var k := 1.0 - exp(-dt * 8.0)
	lo = minf(lerpf(lo, mid - half, k), a - half * 0.04)
	hi = maxf(lerpf(hi, mid + half, k), b + half * 0.04)


# ================================================================ events
func _on_news(id: String, what: String, dir: int, _tip_id: String) -> void:
	var t: Dictionary = tips[id]
	var nm: String = String(Db.by_id[id].name).to_upper()
	var line: String
	if what == "CONFIRMED": line = String(t.fax.event).to_upper()
	elif t.kind == "legit": line = "%s: %s" % [String(t.fax.event).to_upper(), ["OLD NEWS, SAYS STREET", "BUYERS UNMOVED", "SELL ON THE FACT"][hash(t.id) % 3] if t.dir > 0 else ["WORST IS OVER, SAYS STREET", "BARGAIN HUNTERS POUNCE", "ALREADY PRICED IN"][hash(t.id) % 3]]
	else: line = ["%s: NO TRUTH IN RUMOURS", "%s DENIES EVERYTHING", "%s: 'NEVER HEARD OF IT'"][hash(t.id) % 3] % nm
	_log("%s  %s" % [id, line], Px.AMBER)
	var mine: bool = m.positions.has(id)
	if mine or id == sel:
		if mine and sel != id: _select(id)
		banner = {"text": line, "name": nm, "dir": dir, "life": 4.6}
		slow = 4.2
		Sfx.play("news")
		Fx.impact(1.0)
	else: Sfx.play("beep_ok", 0.6)


func _on_closed(p: Dictionary) -> void:
	var up: bool = p.pnl >= 0.0
	_log("%s %s CLOSED AT %.2f   %s%s" % [p.ticker, "LONG" if p.dir > 0 else "SHORT", p.exit, "+" if up else "", Cal.money(p.pnl)], Px.CRT if up else Px.HOT)
	result = {"pnl": p.pnl, "life": 2.6, "forced": p.liquidated, "t": p.ticker, "pct": p.pnl / p.stake}
	if p.liquidated: return
	Sfx.play("win" if up else "lose", clampf(0.45 + absf(p.pnl) / maxf(1.0, p.stake), 0.45, 1.0))
	if up: Sfx.play("cash", 0.7)
	Fx.impact(clampf(absf(p.pnl / p.stake) * 1.4, 0.15, 0.9))


func _on_margin(p: Dictionary) -> void:
	_log("MARGIN CALL. %s SOLD FOR YOU." % p.ticker, Px.HOT)
	Sfx.play("alarm")
	Fx.impact(1.6)


func _log(s: String, c: Color) -> void:
	log_lines.append({"t": s, "c": c, "at": "" if m == null else Cal.clock(Market.OPEN + m.minute)})
	if log_lines.size() > 3: log_lines.pop_front()


# ================================================================ input
## A finger can run down the listings: the chart follows it.
func dragged(_d: Vector2) -> void:
	if not down.begins_with("co:") or not Opts.touch: return
	var id := _hit(mouse)
	if id.begins_with("co:") and id != down:
		down = id
		_select(id.substr(3))
		Sfx.play("notch", 0.4)


func pressed(id: String) -> void:
	if Opts.touch and id.begins_with("co:"): _select(id.substr(3))
	if id == "slider": Sfx.play("notch", 0.4)
	if id == "exec":
		if blocked() == "": Sfx.play("bigkey")
		else: Sfx.play("beep_err", 0.7)


func clicked(id: String) -> void:
	if id.begins_with("co:"):
		_select(id.substr(3))
		Sfx.play("key%d" % randi_range(1, 3), 0.6)
	elif id.begins_with("sp:"):
		speed = int(id.substr(3))
		Sfx.play("click", 0.7)
	elif id.begins_with("fr:"):
		frac = float(id.substr(3))
		Sfx.play("notch", 0.7)
	elif id.begins_with("lv:"):
		lev = float(id.substr(3))
		Sfx.play("notch", 0.8, 0.9 + lev * 0.03)
	else:
		match id:
			"long": side = 1; Sfx.play("click")
			"short": side = -1; Sfx.play("click", 1.0, 0.85)
			"exec": execute()
			"done": leave()


func execute() -> void:
	if warm < 1.8 or blocked() != "": return
	if not pos().is_empty():
		m.close(sel)
		return
	var p := m.open(sel, side, stake(), lev, tip())
	if p.is_empty(): return
	_log("%s %s  %s AT %.2f  %s" % ["BOUGHT" if side > 0 else "SHORTED", sel, Cal.money(p.notional), p.entry, "x%d" % int(p.lev) if p.lev > 1.0 else ""], Px.CRT)
	Fx.impact(0.35)


func leave() -> void:
	active = false
	Sfx.play("powerdown", 0.8)
	Fx.mood(0.0)
	Game.settle_market(m)
	finished.emit()


func wheel(dir: int) -> void:
	_select(order[posmod(order.find(sel) + dir, order.size())])


func free_hand() -> bool: return true


func place() -> String:
	return "over" if m.over() and closed_for > 1.2 else ""


func home() -> Vector2:
	return zone_center("done") if place() == "over" else KEY + Vector2(66, 22)


func prompts() -> Array:
	return [["A", "LOG OFF"]] if place() == "over" else []      # the rest are drawn where they act


## The whole order can be made without moving the hand: listings, stake, side, borrowing, the big key.
func nudge(d: Vector2) -> bool:
	if m.over(): return false
	if d.y != 0.0:
		wheel(int(d.y))
		Sfx.play("notch", 0.4)
	elif pos().is_empty():
		var steps := [0.1, 0.25, 0.5, 1.0]
		var i := 0
		for k in 4:
			if absf(steps[k] - frac) < absf(steps[i] - frac): i = k
		frac = steps[clampi(i + int(d.x), 0, 3)]
		Sfx.play("notch", 0.7)
	return true


func scroll(rows: int) -> void:
	wheel(signi(rows))


func pad(b: String) -> void:
	if m.over():
		if closed_for > 1.2 and b == "X": leave()
		return
	match b:
		"X":
			pressed("exec")
			execute()
		"VIEW": clicked("sp:%d" % ((speed + 1) % 3))
		"Y":
			if pos().is_empty() and (side < 0 or Game.can_short()): clicked("short" if side > 0 else "long")
		"LB", "RB":
			if not pos().is_empty(): return
			var can := LEVS.filter(func(l: float) -> bool: return l <= Game.max_leverage())
			clicked("lv:%.0f" % can[clampi(can.find(lev) + (1 if b == "RB" else -1), 0, can.size() - 1)])


func key(ev: InputEventKey) -> void:
	if ev.echo: return
	match ev.keycode:
		KEY_SPACE, KEY_ENTER:
			if m.over(): leave()
			else:
				pressed("exec")
				execute()
		KEY_UP: wheel(-1)
		KEY_DOWN: wheel(1)
		KEY_1, KEY_2, KEY_3: speed = ev.keycode - KEY_1


# ================================================================ drawing
func paint() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Px.CRT_BG)
	if warm < 1.5:
		_boot()
		return
	if down == "slider" and not Opts.pad: frac = clampf(snappedf((mouse.x - 482.0) / 148.0, 0.05), 0.05, 1.0)
	_top()
	_list()
	_chart()
	_strip()
	_ticket()
	if _hint() == "": _tape()
	else: _broker(_hint())
	if not banner.is_empty(): _banner()
	if not result.is_empty(): _result()
	if m.over() and closed_for > 1.2: _summary()


func _panel(r: Rect2, title := "", c := Px.CRT_DARK) -> void:
	Px.frame(self, r, c)
	if title != "":
		var w := Px.width("fix5x7", title)
		draw_rect(Rect2(r.position + Vector2(6, 0), Vector2(w + 6, 1)), Px.CRT_BG)
		Px.text(self, "fix5x7", r.position + Vector2(9, -3), title, Px.CRT_DIM)


func _boot() -> void:
	var lines := ["CARROW & BOYLE  REMOTE FLOOR ACCESS", "", "DIALLING ................ OK", "CARRIER 33600 ........... OK", "ACCOUNT %s" % Cal.money(m.cash), "%d TIP%s LOADED" % [tips.size(), "" if tips.size() == 1 else "S"], "", "OPENING BELL IN"]
	for i in mini(lines.size(), int(warm / 0.16) + 1): Px.text(self, "fix6x10", Vector2(40, 60 + i * 14), lines[i], Px.CRT)
	if warm > 1.15: Px.text(self, "fix10x20", Vector2(140, 152), "09:30", Px.AMBER)


func _top() -> void:
	draw_rect(Rect2(4, 3, 632, 16), Px.CRT_DARK)
	Px.text(self, "fix8x13b", Vector2(8, 4), Cal.clock(Market.OPEN + m.minute), Px.AMBER)
	draw_rect(Rect2(48, 10, 100, 2), Px.CRT_BG)
	draw_rect(Rect2(48, 10, 100.0 * m.minute / Market.MINUTES, 2), Px.CRT)
	Px.text(self, "fix5x8", Vector2(160, 7), "CASH", Px.CRT_DIM)
	Px.text(self, "fix6x10", Vector2(184, 6), Cal.money(m.cash), Px.CRT)
	Px.text(self, "fix5x8", Vector2(268, 7), "WORTH", Px.CRT_DIM)
	Px.text(self, "fix6x10", Vector2(297, 6), Cal.money(eq_shown), Px.CRT)
	var d := eq_shown - Game.day_start_cash
	Px.text(self, "fix5x8", Vector2(384, 7), "TODAY", Px.CRT_DIM)
	Px.text(self, "fix6x10", Vector2(413, 6), ("+" if d >= 0.5 else "") + Cal.money(d), Px.CRT if d >= -0.5 else Px.HOT)
	if Opts.pad: Pad.glyph(self, Vector2(506, 11), "VIEW")
	elif not Opts.touch: Px.text(self, "fix5x8", Vector2(520, 7), "SPEED", Px.CRT_DIM, 2)
	for i in 3:
		button("sp:%d" % i, Rect2(526 + i * 37, 4, 34, 14), [">", ">>", "END"][i], Px.AMBER if speed == i else Px.CRT_DIM, Px.CRT_BG, not m.over(), "fix5x8")


func _list() -> void:
	_panel(LIST, "LISTINGS")
	if Opts.pad: Pad.glyph(self, Vector2(LIST.end.x - 18, LIST.position.y + 1), "PADY")
	for i in order.size():
		var id: String = order[i]
		var r := Rect2(LIST.position.x + 2, LIST.position.y + 9 + i * 11.4, LIST.size.x - 4, 11)
		var hot := zone("co:" + id, r)
		var t: bool = tips.has(id)
		var on := id == sel
		var c := Px.AMBER if t else Px.CRT
		if on: draw_rect(r, Px.dim(c, 0.95))
		elif hot: draw_rect(r, Px.dim(c, 0.28))
		var ink := Px.CRT_BG if on else c
		if t: Px.text(self, "fix5x8", r.position + Vector2(3, 2), "!" if m.stocks[id].event.fired else "*", ink)
		if m.positions.has(id): draw_rect(Rect2(r.position + Vector2(10, 4), Vector2(3, 3)), ink)
		Px.text(self, "fix5x8", r.position + Vector2(16, 2), id, ink)
		Px.text(self, "fix5x8", r.position + Vector2(84, 2), "%.2f" % m.price(id), ink, 2)
		var ch := m.change(id) * 100.0
		Px.text(self, "fix5x8", Vector2(r.end.x - 3, r.position.y + 2), "%+.1f%%" % ch, Px.CRT_BG if on else (Px.CRT if ch >= 0.0 else Px.HOT), 2)


func _y(v: float) -> float:
	return PLOT.end.y - (v - lo) / maxf(0.0001, hi - lo) * PLOT.size.y


func _x(minute: float) -> float:
	return PLOT.position.x + minute / Market.MINUTES * PLOT.size.x


func _chart() -> void:
	var s: Dictionary = m.stocks[sel]
	var c: Dictionary = Db.by_id[sel]
	_panel(CHART)
	draw_texture_rect_region(Px.tex("logos"), Rect2(CHART.position + Vector2(4, 3), Vector2(13, 13)), Rect2(c.index * 26, 0, 26, 26), Px.CRT)
	Px.text(self, "fix6x10", CHART.position + Vector2(21, 4), "%s  %s" % [sel, c.name], Px.CRT)
	var ch := m.change(sel) * 100.0
	Px.text(self, "fix6x10", Vector2(CHART.end.x - 6, CHART.position.y + 4), "%.2f  %+.1f%%" % [s.price, ch], Px.CRT if ch >= 0.0 else Px.HOT, 2)
	# the news window you paid for with your morning
	var t := tip()
	if not t.is_empty():
		var x0 := _x(t.window[0])
		var x1 := _x(t.window[1])
		var fired: bool = s.event.fired
		var pulse := 0.12 + (0.06 * sin(Time.get_ticks_msec() / 160.0) if m.minute >= t.window[0] and not fired else 0.0)
		draw_rect(Rect2(x0, PLOT.position.y, x1 - x0, PLOT.size.y), Px.dim(Px.AMBER, 0.05 if fired else pulse))
		if not fired:
			for yy in range(int(PLOT.position.y), int(PLOT.end.y), 5):
				draw_rect(Rect2(roundf(x0), yy, 1, 3), Px.dim(Px.AMBER, 0.6))
				draw_rect(Rect2(roundf(x1), yy, 1, 3), Px.dim(Px.AMBER, 0.6))
			Px.text(self, "fix5x7", Vector2((x0 + x1) / 2.0, PLOT.position.y + 2), "NEWS DUE", Px.AMBER, 1)
		else:
			var nx := _x(s.event.at)
			draw_rect(Rect2(roundf(nx), PLOT.position.y, 1, PLOT.size.y), Px.dim(Px.AMBER, 0.7))
			Px.text(self, "fix5x7", Vector2(nx + 3, PLOT.position.y + 2), "NEWS", Px.AMBER)
	# grid
	var step := _nice((hi - lo) / 4.0)
	var g := ceilf(lo / step) * step
	while g < hi:
		var y := roundf(_y(g))
		Px.dash(self, Vector2(PLOT.position.x, y), PLOT.size.x, Px.CRT_DARK, 2, 4)
		Px.text(self, "fix5x7", Vector2(PLOT.end.x + 4, y - 3), "%.2f" % g, Px.CRT_DIM)
		g += step
	for hr in range(10, 16):
		var hx := roundf(_x(hr * 60 - Market.OPEN))
		draw_rect(Rect2(hx, PLOT.end.y, 1, 3), Px.CRT_DIM)
		Px.text(self, "fix5x7", Vector2(hx + 2, PLOT.end.y - 6), str(hr), Px.CRT_DARK.lightened(0.15))
	# entry and ruin
	var p := pos()
	if not p.is_empty():
		var ey := roundf(_y(p.entry))
		Px.dash(self, Vector2(PLOT.position.x, ey), PLOT.size.x, Color.WHITE, 4, 3)
		draw_rect(Rect2(PLOT.end.x + 1, ey - 4, 34, 9), Color.WHITE)
		Px.text(self, "fix5x7", Vector2(PLOT.end.x + 4, ey - 3), "%.2f" % p.entry, Px.CRT_BG)
		var ruin: float = _ruin(p)
		if ruin > lo and ruin < hi:
			var ry := roundf(_y(ruin))
			Px.dash(self, Vector2(PLOT.position.x, ry), PLOT.size.x, Px.HOT, 2, 2)
			Px.text(self, "fix5x7", Vector2(PLOT.position.x + 3, ry - 7), "MARGIN CALL", Px.HOT)
	# the line itself
	var h: PackedFloat32Array = s.hist
	var ref: float = p.entry if not p.is_empty() else s.open
	var good := func(v: float) -> bool: return v >= ref if p.is_empty() or p.dir > 0 else v <= ref
	var prev := Vector2(_x(0), _y(h[0]))
	for i in range(1, h.size()):
		var q := Vector2(_x(i), _y(h[i]))
		var col := Px.CRT if good.call(h[i]) else Px.HOT
		if not p.is_empty() and i < p.at: col = Px.dim(Px.CRT, 0.45)
		draw_line(prev, q, Px.dim(col, 0.22), 4.0)
		draw_line(prev, q, col, 1.0)
		prev = q
	var beat := 1.0 + absf(sin(Time.get_ticks_msec() / 120.0)) * 1.5
	var head := Px.CRT if good.call(h[-1]) else Px.HOT
	draw_circle(prev, 3.0 + beat, Px.dim(head, 0.28))
	draw_rect(Rect2(prev.round() - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)


func _ruin(p: Dictionary) -> float:
	# price at which stake + pnl = MAINTENANCE * stake
	var room: float = (p.stake * (1.0 - Market.MAINTENANCE) - p.fee) / p.notional
	return p.entry * (1.0 - room * p.dir)


func _nice(v: float) -> float:
	var e := pow(10.0, floorf(log(maxf(v, 0.0001)) / log(10.0)))
	for k: float in [1.0, 2.0, 5.0, 10.0]:
		if v <= k * e: return k * e
	return 10.0 * e


func _strip() -> void:
	_panel(STRIP, "POSITION")
	var o := STRIP.position
	var p := pos()
	if p.is_empty():
		if m.positions.is_empty(): Px.text(self, "fix6x10", STRIP.get_center() + Vector2(0, -9), "NO POSITION", Px.CRT_DIM, 1)
		else:
			var names: Array = m.positions.keys()
			Px.text(self, "fix6x10", STRIP.get_center() + Vector2(0, -9), "OPEN ELSEWHERE: " + ", ".join(names), Px.AMBER, 1)
		var t := tip()
		var s := ""
		if not t.is_empty() and not m.stocks[sel].event.fired:
			s = "THE CLOSER TO THE NEWS YOU BUY, THE LOUDER IT LOOKS." if m.minute < t.window[0] else "THE NEWS COULD LAND ANY MINUTE."
		elif t.is_empty(): s = "ORDINARY TRADES HIDE THE OTHER KIND."
		Px.text(self, "fix5x8", STRIP.get_center() + Vector2(0, 6), s, Px.CRT_DIM, 1)
		return
	var g := m.pnl(p)
	var c := Px.CRT if g >= 0.0 else Px.HOT
	Px.text(self, "fix6x10", o + Vector2(8, 7), "%s %s" % ["LONG" if p.dir > 0 else "SHORT", Cal.money(p.notional)], Px.CRT)
	Px.text(self, "fix5x8", o + Vector2(8, 20), "%s OF IT YOURS%s" % [Cal.money(p.stake), "" if p.lev <= 1.0 else ", %dx" % int(p.lev)], Px.CRT_DIM)
	var big := ("+" if g >= 0.0 else "") + Cal.money(g)
	Px.text(self, "helv24b", Vector2(STRIP.end.x - 8, o.y + 6), big, c, 2)
	Px.text(self, "fix6x13", Vector2(STRIP.end.x - 8, o.y + 34), "%+.1f%% ON YOUR MONEY" % (g / p.stake * 100.0), c, 2)
	# how much rope is left
	var rope := clampf((p.stake + g) / p.stake, 0.0, 2.0)
	var bar := Rect2(o + Vector2(8, 60), Vector2(310, 8))
	Px.frame(self, bar.grow(1), Px.CRT_DARK)
	var zero := bar.position.x + bar.size.x * 0.5
	var at := bar.position.x + bar.size.x * rope / 2.0
	draw_rect(Rect2(minf(zero, at), bar.position.y, absf(at - zero), 8), c)
	var ruin := bar.position.x + bar.size.x * Market.MAINTENANCE / 2.0
	draw_rect(Rect2(bar.position.x, bar.position.y, ruin - bar.position.x, 8), Px.dim(Px.HOT, 0.35))
	draw_rect(Rect2(ruin, bar.position.y - 3, 1, 14), Px.HOT)
	draw_rect(Rect2(zero, bar.position.y - 3, 1, 14), Color.WHITE)
	Px.text(self, "fix5x7", Vector2(ruin + 3, bar.end.y + 4), "MARGIN CALL", Px.HOT)
	Px.text(self, "fix5x7", Vector2(zero, bar.end.y + 4), "EVEN", Px.CRT_DIM, 1)
	Px.text(self, "fix5x7", Vector2(bar.end.x, bar.end.y + 4), "DOUBLED", Px.CRT_DIM, 2)


func _ticket() -> void:
	_panel(TICKET, "ORDER")
	var x := TICKET.position.x + 6
	var y := TICKET.position.y + 7
	var w := 148.0
	var t := tip()
	var p := pos()
	var box := Rect2(x, y, w, 60)
	if t.is_empty():
		_panel(box)
		Px.text(self, "fix6x10", Vector2(x + 6, y + 6), "NO TIP ON THIS ONE", Px.CRT)
		Px.text(self, "fix5x8", Vector2(x + 6, y + 21), "Counts as cover.", Px.CRT_DIM)
		var n := public_left()
		if n > 50: Px.text(self, "fix5x8", Vector2(x + 6, y + 33), "Trades left: no limit", Px.CRT_DIM)
		else:
			Px.text(self, "fix5x8", Vector2(x + 6, y + 33), "Trades left: %d" % maxi(0, n), Px.CRT if n > 0 else Px.HOT)
			Px.text(self, "fix5x7", Vector2(x + 6, y + 46), "UNDER $25K: 3 PER 5 DAYS", Px.CRT_DIM)
	else:
		draw_rect(box, Color("2a1f06"))
		Px.frame(self, box, Px.AMBER)
		Px.text(self, "fix5x8", Vector2(x + 6, y + 5), "TIP %s" % t.id, Px.AMBER)
		Px.text(self, "fix5x8", Vector2(x + w - 6, y + 5), t.source, Px.AMBER, 2)
		Px.text(self, "fix6x13", Vector2(x + 6, y + 15), "GO LONG" if int(t.fax.action) > 0 else "GO SHORT", Px.AMBER)
		Px.text(self, "fix5x8", Vector2(x + w - 6, y + 18), "SURE %d%%" % roundi(t.odds * 100), Px.AMBER, 2)
		Px.text(self, "fix5x8", Vector2(x + 6, y + 33), "NEWS %s - %s" % [Cal.clock(Market.OPEN + t.window[0]), Cal.clock(Market.OPEN + t.window[1])], Px.AMBER)
		Px.text(self, "fix5x8", Vector2(x + 6, y + 45), "ROOM FOR %s" % Cal.cash(m.cap_for(t)), Px.dim(Px.AMBER, 0.75))
	y += 66
	var live := p.is_empty() and not m.over()
	button("long", Rect2(x, y, 72, 22), "BUY", Px.CRT if side > 0 else Px.CRT_DIM, Px.CRT_DARK if side > 0 else Px.CRT_BG, live, "fix6x13")
	button("short", Rect2(x + 76, y, 72, 22), "SHORT", Px.HOT if side < 0 else Px.CRT_DIM, Color("3a0f0b") if side < 0 else Px.CRT_BG, live and Game.can_short(), "fix6x13")
	if Opts.pad and live and (side < 0 or Game.can_short()): Pad.glyph(self, Vector2(x + 68, y + 11), "Y")
	y += 28
	Px.text(self, "fix5x8", Vector2(x, y), "STAKE", Px.CRT_DIM)
	if Opts.pad and live: Pad.glyph(self, Vector2(x + 29, y + 4), "PADX")
	Px.text(self, "fix6x10", Vector2(x + w, y - 1), Cal.money(p.stake if not p.is_empty() else stake()), Px.CRT, 2)
	y += 11
	var sl := Rect2(x, y, w, 12)
	zone("slider", sl.grow(2), live)
	Px.frame(self, sl, Px.CRT_DIM)
	draw_rect(Rect2(x + 1, y + 1, (w - 2) * frac, 10), Px.CRT if live else Px.CRT_DARK)
	y += 16
	for i in 4:
		var f: float = [0.1, 0.25, 0.5, 1.0][i]
		button("fr:%.2f" % f, Rect2(x + i * 37.5, y, 35, 17), ["10%", "25%", "50%", "ALL"][i], Px.CRT if is_equal_approx(frac, f) else Px.CRT_DIM, Px.CRT_BG, live, "fix5x8")
	y += 21
	if Opts.pad and live and Game.max_leverage() > 1.0:
		Pad.glyph(self, Vector2(x + 1, y + 9), "LB")
		Pad.glyph(self, Vector2(x + 19, y + 9), "RB")
	else: Px.text(self, "fix5x8", Vector2(x, y + 5), "BORROW", Px.CRT_DIM)
	for i in 4:
		var ok: bool = LEVS[i] <= Game.max_leverage()
		button("lv:%.0f" % LEVS[i], Rect2(x + 38 + i * 28, y, 26, 17), "%dx" % int(LEVS[i]), Px.AMBER if is_equal_approx(lev, LEVS[i]) else Px.CRT_DIM, Px.CRT_BG, live and ok, "fix5x8")
	y += 22
	var cap := m.cap_for(t)
	var size: float = p.notional if not p.is_empty() else minf(stake() * lev, cap)
	Px.text(self, "fix5x8", Vector2(x, y), "ORDER", Px.CRT_DIM)
	Px.text(self, "fix6x10", Vector2(x + w, y - 1), Cal.money(size) + (" MAX" if p.is_empty() and stake() * lev > cap else ""), Px.CRT, 2)
	y += 12
	Px.text(self, "fix5x8", Vector2(x, y), "WIPED OUT AT", Px.CRT_DIM)
	var l: float = p.lev if not p.is_empty() else lev
	Px.text(self, "fix5x8", Vector2(x + w, y), "%s%.0f%%" % ["-" if side > 0 else "+", (1.0 - Market.MAINTENANCE) / l * 100.0], Px.HOT if l >= 5.0 else Px.CRT, 2)
	y += 11
	Px.text(self, "fix5x8", Vector2(x, y), "NOISE", Px.CRT_DIM)
	var noise := _noise(size, l)
	for i in 10: draw_rect(Rect2(x + 60 + i * 9, y, 7, 7), (Px.CRT if i < 4 else (Px.AMBER if i < 7 else Px.HOT)) if i < noise else Px.CRT_DARK)
	# the key
	var why := blocked()
	var open := not p.is_empty()
	var over_key := zone("exec", Rect2(KEY, Vector2(132, 44)), not m.over())
	var held_key := down == "exec" and over_key and why == ""
	var kt := Px.tex("key_down" if held_key else "key_up")
	draw_texture(kt, KEY, Color(0.35, 0.35, 0.35) if why != "" else (Color(1.15, 1.15, 1.15) if over_key else Color.WHITE))
	var label := why if why != "" else ("CLOSE IT" if open else "EXECUTE")
	var fnt := "fix8x13b" if label.length() <= 9 else "fix5x8"
	Px.text(self, fnt, KEY + Vector2(66, (17 if held_key else 15) + (0 if fnt == "fix8x13b" else 3)), label, Color("ffe9d8"), 1)
	if Opts.pad and why == "": Pad.glyph(self, KEY + Vector2(12, 21 if held_key else 19), "X")


## Rough preview of how loud this trade would look to the Enforcement Division, 0..10.
func _noise(notional: float, l: float) -> int:
	var t := tip()
	if t.is_empty(): return 0
	var at: int = pos().get("at", m.minute)
	var p := {"notional": notional, "at": at, "lev": l, "pnl": 1.0, "ticker": sel}
	var guess := t.duplicate()
	guess.kind = "legit"
	guess.news = int(m.stocks[sel].event.at) if m.stocks[sel].event.fired else (t.window[0] + t.window[1]) / 2
	return clampi(ceili(float(Heat.insider_trade(p, guess, m.cap_for(t), Game.streak, Game.last_sector == t.sector, "scrambler" in Game.owned)[0]) / 1.8), 1, 10)


## Day one and two: the Broker talks you through it over the wire.
func _hint() -> String:
	if not Opts.hints or m.over(): return ""
	if Game.day == 1 and Game.path == "syndicate" and not tips.is_empty():
		var id: String = tips.keys()[0]
		if m.done.any(func(p: Dictionary) -> bool: return p.insider): return "That is the whole job. Trade something dull for cover if you like, or press END to run to the close."
		if m.positions.has(id):
			if not m.stocks[id].event.fired: return "You are in. Now sit on your hands. The news lands somewhere between the dashed lines."
			return "There it is. Let it run, but not forever. Press the key again to CLOSE IT."
		if sel != id: return "%s is the one with the star. %s." % [id, "Go to it with the D-pad" if Opts.pad else Opts.tap(true) + " it"]
		if m.stocks[id].event.fired: return "You missed it. It happens once."
		return "Your tip is loaded. News lands between the dashed lines. Pick a stake and press EXECUTE before it does."
	if Game.day == 1 and Game.path == "straight" and m.done.is_empty() and m.positions.is_empty(): return "Three stories in the Courier, three companies that will drift all day. Buy the good news. Short the bad."
	if Game.day == 2 and m.done.is_empty() and m.positions.is_empty(): return "You can borrow now. 2x wins double and loses double. At the red line they sell you out."
	return ""


func _broker(s: String) -> void:
	draw_rect(TAPE, Px.LCD)
	Px.frame(self, TAPE, Px.LCD_INK)
	Px.text(self, "fix5x8", TAPE.position + Vector2(9, 5), "BROKER" if Game.path == "syndicate" else "YOU", Color("5c6b34"))
	Px.para(self, "fix6x10", TAPE.position + Vector2(9, 15), s, 612, Px.LCD_INK, 1)


func _tape() -> void:
	_panel(TAPE, "WIRE")
	for i in log_lines.size():
		var l: Dictionary = log_lines[i]
		var y := TAPE.position.y + 6 + i * 11
		var a := 1.0 if i == log_lines.size() - 1 else 0.6
		Px.text(self, "fix5x8", Vector2(TAPE.position.x + 8, y + 1), l.at, Px.dim(Px.CRT_DIM, a))
		Px.text(self, "fix6x10", Vector2(TAPE.position.x + 42, y), l.t, Px.dim(l.c, a))


## The headline takes over the wire, so the chart and your money stay in view while it lands.
func _banner() -> void:
	var c := Px.CRT if banner.dir > 0 else Px.HOT
	if fmod(banner.life, 0.24) < 0.12 and banner.life > 3.7 and not Opts.calm: c = Color.WHITE
	var ls := Px.lines("fix8x13b", banner.text, 612)
	var h := 20 + ls.size() * 14
	var r := Rect2(TAPE.position.x, TAPE.end.y - h, TAPE.size.x, h)
	draw_rect(r, c)
	Px.text(self, "fix6x10", r.position + Vector2(9, 4), "NEWS   %s   %s" % [banner.name, "UP" if banner.dir > 0 else "DOWN"], Px.CRT_BG)
	for i in ls.size(): Px.text(self, "fix8x13b", r.position + Vector2(9, 15 + i * 14), ls[i], Px.CRT_BG)


func _result() -> void:
	var up: bool = result.pnl >= 0.0
	var c := Px.CRT if up else Px.HOT
	var a := minf(1.0, result.life * 2.0)
	var r := Rect2(CHART.position + Vector2(30, 84), Vector2(CHART.size.x - 60, 56))
	draw_rect(r, Color(0.01, 0.05, 0.03, 0.94 * a))
	Px.frame(self, r, Px.dim(c, a))
	var head := "MARGIN CALL" if result.forced else ("%s CLOSED" % result.t)
	Px.text(self, "fix6x10", Vector2(r.get_center().x, r.position.y + 6), head, Px.dim(c, a), 1)
	var shown: float = result.pnl * clampf((2.6 - result.life) / 0.7, 0.0, 1.0)
	Px.text(self, "helv24b", Vector2(r.get_center().x, r.position.y + 18), ("+" if up else "") + Cal.money(shown), Px.dim(c, a), 1)


func _summary() -> void:
	var r := Rect2(170, 90, 278, 150)
	draw_rect(r, Px.CRT_BG)
	Px.frame(self, r, Px.CRT)
	Px.text(self, "fix6x13", Vector2(r.get_center().x, r.position.y + 8), "MARKET CLOSED", Px.CRT, 1)
	var y := r.position.y + 28
	if m.done.is_empty(): Px.text(self, "fix6x10", Vector2(r.get_center().x, y + 14), "You did not trade.", Px.CRT_DIM, 1)
	var shown := m.done.slice(-5)
	for p: Dictionary in shown:
		Px.text(self, "fix6x10", Vector2(r.position.x + 14, y), "%s %s" % ["LONG " if p.dir > 0 else "SHORT", p.ticker], Px.AMBER if p.insider else Px.CRT_DIM)
		Px.text(self, "fix6x10", Vector2(r.end.x - 14, y), ("+" if p.pnl >= 0.0 else "") + Cal.money(p.pnl), Px.CRT if p.pnl >= 0.0 else Px.HOT, 2)
		y += 12
	var d := m.cash - Game.day_start_cash
	draw_rect(Rect2(r.position.x + 14, r.end.y - 52, r.size.x - 28, 1), Px.CRT_DIM)
	Px.text(self, "fix6x13", Vector2(r.position.x + 14, r.end.y - 47), "ON THE DAY", Px.CRT)
	Px.text(self, "fix6x13", Vector2(r.end.x - 14, r.end.y - 47), ("+" if d >= 0.0 else "") + Cal.money(d), Px.CRT if d >= 0.0 else Px.HOT, 2)
	button("done", Rect2(r.get_center().x - 60, r.end.y - 25, 120, 17), "LOG OFF", Px.AMBER, Px.CRT_BG, true, "fix6x13")
