extends Node
## Headless checks for everything that is not a picture.
##   all:   godot --headless res://tests/tests.tscn
##   some:  godot --headless res://tests/tests.tscn -- packets market     (groups are independent; see tests/run.sh)

const GROUPS := ["calendar", "content", "packets", "market", "heat", "shredding", "ledger", "endings", "saves", "evening", "numbers", "adverts", "jumps", "strokes"]

var passed := 0
var failed := 0


func ok(cond: bool, what: String) -> void:
	if cond: passed += 1
	else:
		failed += 1
		printerr("  FAIL  ", what)


func _ready() -> void:
	var save_backup: PackedByteArray = FileAccess.get_file_as_bytes(Game.SAVE) if Game.has_save() else PackedByteArray()
	var wanted := OS.get_cmdline_user_args()
	for t: String in (wanted if not wanted.is_empty() else PackedStringArray(GROUPS)):
		var before := failed
		call("_" + t)
		print("%s  %s" % ["ok  " if failed == before else "FAIL", t])
	if Game.has_save(): DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE))
	if not save_backup.is_empty():
		var f := FileAccess.open(Game.SAVE, FileAccess.WRITE)
		f.store_buffer(save_backup)
	print("\n%d checks passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


func _calendar() -> void:
	ok(Cal.short(1) == "MON 04 OCT", "day 1 is Monday 4 October")
	ok(Cal.short(5) == "FRI 08 OCT", "day 5 is that Friday")
	ok(Cal.short(6) == "MON 11 OCT", "day 6 skips the weekend")
	ok(Cal.full(0) == "01 OCT 1999", "day 0 is the previous Friday")
	ok(Cal.weekend(3) == "SAT 09 OCT" and Cal.weekend(5, true) == "SUN 10 OCT", "weekends")
	ok(Cal.money(-1234567.0) == "-$1,234,567" and Cal.money(999.0) == "$999", "money")
	for d in range(1, 60): ok(not Cal.short(d).begins_with("S"), "day %d is a weekday" % d)


func _content() -> void:
	ok(Db.companies.size() == 24, "24 companies")
	for c: Dictionary in Db.companies:
		for i in 3: ok(Db.signatures.has("%s:%d" % [c.id, i]), c.id + " signatures")
		ok(Db.SECTOR_NAME.has(c.sector), c.id + " sector")
	var nums := {}
	for id: String in Db.informants: nums[Db.informants[id].fax] = id
	ok(nums.size() == Db.informants.size(), "fax numbers are unique")
	for r: Dictionary in Db.rules:
		for f: String in r.flaws: ok(Tips.FLAW_FIELDS.has(f) and Tips.FLAW_TEXT.has(f), "flaw %s is described" % f)
	for u: Dictionary in Db.upgrades:
		if u.has("needs"): ok(Db.upgrade.has(u.needs), u.id + " prerequisite exists")
		if u.has("informant"): ok(Db.informants.has(u.informant), u.id + " informant exists")


## The promise the whole game rests on: real packets are spotless, fakes break exactly one rule, and that
## rule is already in the player's book.
func _packets() -> void:
	var seen := {}
	var kinds := {"legit": 0, "forged": 0, "sting": 0}
	for s in 60:
		Game.begin("syndicate", 1000 + s)
		Game.trust = 60.0
		Game.sources = Db.informants.keys()
		for d in 40:
			var n_legit := 0
			for t: Dictionary in Game.tips:
				kinds[t.kind] += 1
				var bad := Tips.audit(t, Game.day, Game.order)
				if t.kind == "legit":
					n_legit += 1
					ok(bad.is_empty(), "day %d genuine %s breaks %s" % [Game.day, t.company, bad])
				else:
					seen[t.flaw] = true
					ok(bad == [t.flaw], "day %d fake %s: planted %s, page shows %s" % [Game.day, t.company, t.flaw, bad])
					var known: bool = t.flaw in ["burned", "banned"]
					for r: Dictionary in Db.rules_on(Game.day): known = known or t.flaw in r.flaws
					ok(known, "day %d uses %s before it is taught" % [Game.day, t.flaw])
				ok(t.news >= 60 and t.news <= 345, "news lands in the session")
				ok(mini(Px.lines("fix6x10", t.fax.event, 116).size(), Px.lines("fix5x8", t.fax.event, 116).size()) <= 2, "'%s' fits on a fax" % t.fax.event)
			ok(n_legit >= 1, "day %d has something real" % Game.day)
			ok(n_legit < Game.tips.size(), "day %d has something fake" % Game.day)
			Game.ending = ""
			Game.next_day()
			Game.trust = 60.0
	for f: String in Tips.FLAW_FIELDS: ok(seen.has(f), "flaw %s actually appears" % f)
	print("      packets: ", kinds)
	Game.begin("syndicate", 7)
	ok(Game.tips.size() == 2 and Game.tips[0].kind == "forged" and Game.tips[0].flaw == "ticker" and Game.tips[1].kind == "legit", "day 1 is the lesson")


## Everything that night goes by the number on the fax, so no two may share one.
func _numbers() -> void:
	var r := RandomNumberGenerator.new()
	var seen := {}
	var twice := 0
	for sd in 300:
		r.seed = sd
		seen.clear()
		for day in range(12, 16):
			for t: Dictionary in Tips.generate({"day": day, "act": 2, "trust": 60.0, "sources": ["MAGPIE", "MUTT", "LEDGER"], "grudges": {}, "order": {}, "serial": 400 + day * 17}, r):
				if seen.has(t.id): twice += 1
				seen[t.id] = true
	ok(twice == 0, "%d tips shared a number with another" % twice)


## The small ads are set in the largest type that still leaves room for the price.
func _adverts() -> void:
	for u: Dictionary in Db.upgrades:
		var rows := Px.lines("helv8b", u.name, 116).size() + Px.lines("helv8", u.text, 116).size()
		ok(rows * 9 + 3 <= 48, "the advert for %s fits" % u.name)


## The D-pad goes where the eye would.
func _jumps() -> void:
	var grid: Array = []
	for y in 3: for x in 3: grid.append(Rect2(x * 100, y * 40, 80, 20))
	var mid := Vector2(140, 50)
	ok(Pad.next_from(mid, Vector2.RIGHT, grid) == Vector2(240, 50), "right goes right")
	ok(Pad.next_from(mid, Vector2.LEFT, grid) == Vector2(40, 50), "left goes left")
	ok(Pad.next_from(mid, Vector2.UP, grid) == Vector2(140, 10), "up goes up")
	ok(Pad.next_from(mid, Vector2.DOWN, grid) == Vector2(140, 90), "down goes down")
	ok(Pad.next_from(Vector2(240, 50), Vector2.RIGHT, grid) == Vector2(240, 50), "nothing further right: stay")
	ok(Pad.next_from(Vector2(320, 300), Vector2.UP, grid).y == 90.0, "from open desk to the nearest row")


## Marks made by a finger on a memo: rolling taps, open rings, strokes that start too early.
func _strokes() -> void:
	var p := Paper.new()
	p.fields = {"logo": Rect2(8, 7, 26, 26), "address": Rect2(39, 22, 70, 8), "subject": Rect2(8, 48, 90, 11), "body": Rect2(8, 62, 134, 44), "sig": Rect2(8, 128, 88, 25),
		"micro": Rect2(8, 154, 90, 3), "officer": Rect2(8, 157, 80, 9), "mark": Rect2(102, 128, 40, 40)}
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var hit := {}
	for how: String in ["tap", "ring", "under"]:
		for f: String in p.fields:
			for i in 60:
				var b: Rect2 = p.fields[f]
				var c := b.get_center()
				var line := PackedVector2Array()
				if how == "tap":
					line.append(Vector2(r.randf_range(b.position.x, b.end.x), c.y) + Vector2(r.randfn(0, 2), r.randfn(0, 1.5)))
					line.append(line[0] + Vector2(r.randfn(0, 3), r.randfn(0, 2)))
				elif how == "ring":
					var from := r.randf() * TAU
					var turn := r.randf_range(0.72, 1.15) * TAU
					var half := b.size / 2.0 * r.randf_range(1.0, 1.35) + Vector2(5, 5)
					c += Vector2(r.randfn(0, 2.5), r.randfn(0, 2.5))
					for k in 20: line.append(c + Vector2(cos(from + turn * k / 19.0), sin(from + turn * k / 19.0)) * half)
				else:
					for k in 12: line.append(Vector2(lerpf(b.position.x - 5, b.end.x + 5, k / 11.0), b.end.y + 1.5 + r.randfn(0, 0.6)))
				if p.aimed_at(line) == f: hit[how + f] = hit.get(how + f, 0) + 1
			if f != "micro" or how == "under": ok(hit.get(how + f, 0) >= 48, "a finger's %s on the %s is understood (%d of 60)" % [how, f, hit.get(how + f, 0)])
	ok(p.aimed_at(PackedVector2Array([Vector2(145, 4), Vector2(145, 5)])) == "", "a dab at nothing is nothing")
	ok(p.aimed_at(PackedVector2Array([Vector2(60, 5), Vector2(62, 90), Vector2(60, 170)])) == "", "a long swipe is nothing")
	p.free()


func _tip_for_test(kind := "legit") -> Dictionary:
	Game.begin("syndicate", 5)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var t := Tips.make({"day": 9, "act": 1, "trust": 50.0, "sources": ["MAGPIE"], "grudges": {}, "order": {}, "serial": 1}, kind, {}, r)
	t.id = "0001"
	t.due = 9
	t.odds = 1.0 if kind == "legit" else 0.0
	return t


func _market() -> void:
	var t := _tip_for_test()
	t.roll = 0.5
	var ends: Array = []
	for k in 2:
		var m := Market.new()
		m.setup(77, Game.prices, [t], [], 100000.0)
		while m.minute < int(t.news) - 1: m.step()
		var before := m.price(t.company)
		for i in Market.NEWS_LEN + 1: m.step()
		var got := m.price(t.company) / before - 1.0
		ok(absf(got - t.move * t.dir) < 0.03, "news delivers its move (%.3f vs %.3f)" % [got, t.move * t.dir])
		ends.append(m.price(t.company))
	ok(ends[0] == ends[1], "same seed, same session")
	var m := Market.new()
	m.setup(77, Game.prices, [t], [], 100000.0)
	ok(not m.open(t.company, t.dir, 20000.0, 2.0, t).is_empty(), "position opens")
	ok(is_equal_approx(m.cash, 80000.0), "stake leaves cash")
	ok(m.open(t.company, t.dir, 1000.0, 1.0, t).is_empty(), "one position per ticker")
	ok(m.open("MICRO", 1, 90000.0, 1.0).is_empty(), "cannot stake more than cash")
	while not m.over(): m.step()
	ok(m.positions.is_empty() and m.done.size() == 1, "the bell closes everything")
	ok(m.done[0].pnl > 0.0, "a true tip pays")
	ok(is_equal_approx(m.cash, 100000.0 + m.done[0].pnl), "cash reconciles")
	m = Market.new()
	m.setup(77, Game.prices, [t], [], 100000.0)
	var p := m.open(t.company, -int(t.dir), 50000.0, 10.0, t)
	ok(p.notional <= m.cap_for(t) + 0.01, "size is capped")
	while not m.over(): m.step()
	ok(m.done[0].liquidated, "leverage against the news is liquidated")
	ok(m.done[0].exit_at < Market.MINUTES, "and before the bell")


func _heat() -> void:
	var t := _tip_for_test()
	var p := {"ticker": t.company, "notional": 30000.0, "lev": 1.0, "pnl": 500.0, "at": int(t.news) - 10}
	var late: float = Heat.insider_trade(p, t, 60000.0, 0, false, false)[0]
	p.at = int(t.news) - 200
	var early: float = Heat.insider_trade(p, t, 60000.0, 0, false, false)[0]
	ok(late > early, "minutes before the news is louder than hours before")
	ok(Heat.insider_trade(p, t, 60000.0, 0, false, true)[0] < early, "the scrambler helps")
	p.lev = 10.0
	ok(Heat.insider_trade(p, t, 60000.0, 0, false, false)[0] > early, "leverage is loud")
	ok(Heat.insider_trade(p, _tip_for_test("sting"), 60000.0, 0, false, false)[0] >= 34.0, "a trap is a disaster")
	ok(Heat.cover_factor(0) == 1.0 and Heat.cover_factor(2) < Heat.cover_factor(1), "cover trades dilute")


func _shredding() -> void:
	Game.begin("syndicate", 7)
	var cash := Game.cash
	var r := Game.shred(Game.tips[0], "fax.ticker")
	ok(r.proven and Game.cash > cash, "circling the lie pays")
	r = Game.shred(Game.tips[1], "fax.ticker")
	ok(not r.ok and Game.trust < 43.5, "shredding a real one costs trust")
	Game.begin("syndicate", 7)
	r = Game.shred(Game.tips[0], "fax.company")
	ok(r.ok and not r.proven and Game.cash == cash, "right bin, wrong reason: no bounty")


func _ledger() -> void:
	Game.begin("syndicate", 7)
	var c := Game.cash
	Game.bribes = [{"source": "MAGPIE", "amount": 300.0, "tip": "x"}, {"source": "LEDGER", "amount": 100.0, "tip": "y"}]
	Game.settle_ledger([0], 5000.0)
	ok(is_equal_approx(Game.cash, c - 2000.0 - 300.0 - 5000.0), "invoice adds up")
	ok(is_equal_approx(Game.debt, 1_995_000.0), "repayment reaches Brandt")
	ok(Game.grudges.get("LEDGER", 0) == 1 and not Game.grudges.has("MAGPIE"), "only the unpaid bear a grudge")
	Game.begin("syndicate", 7)
	Game.settle_ledger([], 1e12)
	ok(Game.cash >= 0.0 and Game.ending == "", "cannot repay money you do not have")


func _endings() -> void:
	Game.begin("syndicate", 7); Game.cash = 100.0; Game.settle_ledger([], 0.0)
	ok(Game.ending == "margin", "cannot pay the rent: margin called")
	Game.begin("syndicate", 7); Game.heat = 101.0; Game.settle_ledger([], 0.0)
	ok(Game.ending == "scapegoat", "heat 100: raid")
	Game.begin("syndicate", 7); Game.day = 30; Game.settle_ledger([], 0.0)
	ok(Game.ending == "terminated", "deadline missed")
	Game.begin("straight", 7); Game.cash = 900000.0; Game.settle_ledger([], 400000.0)
	ok(Game.ending == "clean", "debt cleared with clean hands")
	Game.begin("syndicate", 7); Game.cash = 3e6; Game.insider_trades = 4; Game.settle_ledger([], 2e6)
	ok(Game.ending == "" and Game.act == 2 and Game.flags.jury == 19, "dirty money buys Act II")
	Game.day = int(Game.flags.jury); Game.settle_ledger([], 0.0)
	ok(Game.ending == "scapegoat", "the grand jury does not forget")
	Game.begin("syndicate", 7); Game.act = 2; Game.debt = 0.0; Game.insider_trades = 3; Game.flags.jury = 40; Game.flags.leaving = true
	for i in 3:
		Evening.begin_night(); Game.save(); Game.next_day()
	Evening.begin_night()
	ok(Game.ending == "quiet", "three clean days and you are out (got '%s')" % Game.ending)


func _saves() -> void:
	Game.begin("syndicate", 7)
	Game.cash = 12345.5; Game.owned = ["alarm"]; Game.grudges = {"MUTT": 2}; Game.flags = {"x": true}
	Game.save()
	Game.next_day()
	var want: Array = Game.tips.map(func(t: Dictionary) -> String: return t.id + t.company + t.flaw)
	Game.begin("straight", 8)
	# begin() does not touch the file, so the first run is still on disk
	ok(Game.load_run(), "save loads")
	ok(Game.cash == 12345.5 and Game.day == 2 and Game.owned == ["alarm"] and Game.grudges.MUTT == 2, "state survives")
	ok(Game.tips.map(func(t: Dictionary) -> String: return t.id + t.company + t.flaw) == want, "and the next morning is the same morning")
	Game.begin("syndicate", 9, true)
	want = Game.tips.map(func(t: Dictionary) -> String: return t.id + t.company + t.flaw)
	var serial := Game.serial
	Game.begin("straight", 8)
	ok(Game.load_run() and Game.day == 1 and Game.path == "syndicate" and Game.serial == serial, "a run left on day one is still there")
	ok(Game.tips.map(func(t: Dictionary) -> String: return t.id + t.company + t.flaw) == want, "with the same faxes")


func _evening() -> void:
	# a slow start gets a warning, a good one does not
	for made: float in [30_000.0, 200_000.0]:
		Game.begin("syndicate", 5)
		Game.day = 8
		Game.cash = made
		var warned := Evening.begin_night().any(func(m: Dictionary) -> bool: return "done your sums" in m.text[0])
		ok(warned == (made < Evening.PACE[8]), "pace warning at %d" % int(made))
	# every message in every plausible state must be answerable
	for s in 25:
		Game.begin("syndicate", 300 + s)
		for d in 28:
			Game.heat = randf() * 95.0
			Game.trust = randf() * 100.0
			Game.evidence = randi() % 6
			Game.cash = 60000.0
			for m: Dictionary in Evening.begin_night():
				ok(m.text.size() > 0 and m.from != "", "message has words")
				if m.has("choices"):
					var c: Dictionary = m.choices[randi() % m.choices.size()]
					Evening.choose(m.id, c.id)
			if Game.ending != "": break
			Game.next_day()
