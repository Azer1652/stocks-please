extends Node
## The run: everything that is saved, and every rule for changing it. Autoload "Game".
## Views call the verbs below and draw the state; nothing in here knows a scene exists.

signal changed
signal clock_moved(minutes: int)

const SAVE := "user://run.sav"
const RENT := 1200.0
const DATA_FEE := 800.0
const BELL := 570
const KINGPIN := 50_000_000.0
const PDT_FLOOR := 25_000.0
const TERMS := {
	"syndicate": {"cash": 25_000.0, "debt": 2_000_000.0, "deadline": 30},
	"straight": {"cash": 60_000.0, "debt": 400_000.0, "deadline": 30},
}

# -- saved --
var path := "syndicate"
var act := 1
var day := 0
var cash := 0.0
var debt := 0.0
var deadline := 30
var heat := 0.0
var trust := 40.0
var sources: Array = []
var grudges := {}
var owned: Array = []
var pending: Array = []
var prices := {}
var evidence := 0
var insider_trades := 0
var last_insider_day := -9
var last_sector := ""
var streak := 0
var day_trades: Array = []
var used_headlines: Array = []
var flags := {}
var stats := {}
var serial := 400
var run_seed := 0
var ending := ""
# -- rebuilt every morning --
var tips: Array = []
var paper: Array = []
var fluff := ""
var order := {}
var note := {}
var time := 420.0
var report: Array = []
var bribes: Array = []
var interest := 0.0
var day_start_cash := 0.0
var rng := RandomNumberGenerator.new()

const SAVED := ["path", "act", "day", "cash", "debt", "deadline", "heat", "trust", "sources", "grudges", "owned", "pending", "prices", "evidence",
	"insider_trades", "last_insider_day", "last_sector", "streak", "day_trades", "used_headlines", "flags", "stats", "serial", "run_seed", "ending"]


# ================================================================ run
## keep: put the new run on disk at once, so that a closed tab on day one is not a lost run.
func begin(p: String, seed_value := 0, keep := false) -> void:
	path = p
	act = 1
	day = 0
	cash = TERMS[p].cash
	debt = TERMS[p].debt
	deadline = TERMS[p].deadline
	heat = 0.0
	trust = 40.0
	sources = []
	for id: String in Db.informants:
		if Db.informants[id].start: sources.append(id)
	grudges = {}
	owned = []
	pending = []
	prices = {}
	for c: Dictionary in Db.companies: prices[c.id] = c.price
	evidence = 0
	insider_trades = 0
	last_insider_day = -9
	last_sector = ""
	streak = 0
	day_trades = []
	used_headlines = []
	flags = {}
	stats = {"earned": 0.0, "best": 0.0, "worst": 0.0, "caught": 0, "fooled": 0, "burned_good": 0, "missed": 0, "dodged": 0, "trades": 0, "public": 0, "bribes": 0.0, "stiffed": 0, "tips": 0}
	serial = 400
	run_seed = seed_value if seed_value != 0 else randi()
	ending = ""
	if keep: save()
	next_day()


func next_day() -> void:
	day += 1
	rng.seed = hash([run_seed, day])
	report = []
	bribes = []
	interest = 0.0
	day_start_cash = cash
	time = 420.0 - (30.0 if "alarm" in owned else 0.0) - (30.0 if "coffee" in owned else 0.0)
	_roll_order()
	_roll_paper()
	tips = []
	note = {}
	if path == "syndicate":
		tips = Tips.generate({"day": day, "act": act, "trust": trust, "sources": sources, "grudges": grudges, "order": order, "serial": serial}, rng)
		serial += 17
		stats.tips += tips.size()
		if day >= 8 and trust >= 42.0 and rng.randf() < 0.32: note = _broker_note()
	pending = pending.filter(func(t: Dictionary) -> bool: return int(t.due) >= day)
	changed.emit()


func _roll_order() -> void:
	order = {}
	if path != "syndicate" or day < 7 or rng.randf() > 0.42: return
	if rng.randf() < 0.55:
		order = {"source": sources[rng.randi() % sources.size()]}
	else:
		order = {"sector": ["BIO", "TECH", "SHIP", "ENRG", "FOOD"][rng.randi() % 5]}


func _roll_paper() -> void:
	paper = []
	var pool: Array = []
	for i in Db.headlines.size():
		if not used_headlines.has(i): pool.append(i)
	if pool.size() < 4:
		used_headlines = []
		pool = range(Db.headlines.size())
	var seen := {}
	while paper.size() < (3 if path == "straight" else 2) and not pool.is_empty():
		var k: int = pool.pop_at(rng.randi() % pool.size())
		var h: Dictionary = Db.headlines[k]
		if seen.has(h.c): continue
		seen[h.c] = true
		used_headlines.append(k)
		paper.append({"t": h.t, "s": h.s, "c": h.c, "d": int(h.d), "real": rng.randf() < 0.82})
	fluff = Db.fluff[rng.randi() % Db.fluff.size()]


func _broker_note() -> Dictionary:
	var lines := [
		"Doctor paid. Trial data moves to the Row on Friday. Burn this.",
		"Judge H. prefers Swiss francs. Same envelope, same bench.",
		"Three desks on the fourth floor are ours. Do not use their names.",
		"The minister's brother signs for the yacht. Not the minister.",
		"Dues collected this quarter: 11.4M. Division has nobody inside. Yet.",
	]
	return {"text": lines[(evidence + day) % lines.size()], "status": "open"}


# ================================================================ morning
func spend(minutes: float) -> void:
	time = minf(BELL, time + minutes)
	clock_moved.emit(int(minutes))


func registry_cost() -> float:
	return 1.0 if "modem" in owned else 4.0


func queued() -> Array:
	return tips.filter(func(t: Dictionary) -> bool: return t.status == "queued")


func pull() -> Dictionary:
	var q := queued()
	if q.is_empty(): return {}
	q[0].status = "open"
	return q[0]


## Odds that a genuine tip plays out as written. Shown to the player as CONVICTION for every packet,
## real or not: it measures how hard you looked, not whether you were right.
func conviction(tip: Dictionary) -> float:
	return (0.70 + 0.30 * Tips.thoroughness(tip, day)) * float(Db.informants[tip.source].rel)


func feed(tip: Dictionary) -> void:
	tip.status = "fed"
	tip.odds = conviction(tip)
	var half: float = lerpf(75.0, 25.0, Tips.thoroughness(tip, day)) * (0.5 if "wire" in owned else 1.0)
	var r := RandomNumberGenerator.new()
	r.seed = hash([run_seed, tip.id, "window"])
	var mid := clampf(tip.news + r.randf_range(-0.6, 0.6) * half, half, 390.0 - half)
	tip.window = [int(mid - half), int(mid + half)]
	if int(tip.due) > day: pending.append(tip)
	if tip.kind != "legit": stats.fooled += 1


## What the Broker pays for proof that this one is a fake. The same for every packet of its size, real or not.
func bounty(tip: Dictionary) -> float:
	return [0.0, 900.0, 3000.0, 15000.0, 90000.0][tip.tier]


## Shred a packet; `field` is what the red pen circled, if anything. Returns what the Broker makes of it.
func shred(tip: Dictionary, field := "") -> Dictionary:
	tip.status = "shredded"
	if tip.kind == "legit":
		trust = maxf(0.0, trust - 4.0)
		stats.burned_good += 1
		return {"ok": false, "text": "REF %s WAS GOOD. THAT WAS MY MONEY YOU SHREDDED." % tip.id}
	if tip.kind == "sting": stats.dodged += 1
	if Tips.caught(tip, field):
		var pay := bounty(tip)
		cash += pay
		trust = minf(100.0, trust + 3.0)
		stats.caught += 1
		if tip.kind == "sting": heat = maxf(0.0, heat - 4.0)
		return {"ok": true, "proven": true, "pay": pay, "text": "GOOD EYE. %s FOR PROOF OF A FAKE." % Cal.money(pay)}
	trust = minf(100.0, trust + 0.5)
	return {"ok": true, "proven": false, "text": "FAKE, YES. CIRCLE THE LIE AND I PAY FOR IT." if field == "" else "FAKE, YES. BUT THAT IS NOT WHAT WAS WRONG WITH IT."}


func file_note(keep: bool) -> void:
	note.status = "kept" if keep else "burned"
	if keep: evidence += 1
	else: trust = minf(100.0, trust + 1.5)


# ================================================================ market
func unlocked() -> Array:
	var out: Array = tips.filter(func(t: Dictionary) -> bool: return t.status == "fed" and int(t.due) == day)
	out.append_array(pending.filter(func(t: Dictionary) -> bool: return int(t.due) == day and int(t.day) != day))
	return out


func open_market() -> Market:
	for t: Dictionary in tips:
		if t.status == "queued" or t.status == "open":
			if t.kind == "legit":
				stats.missed += 1
				trust = maxf(0.0, trust - 1.0)
			t.status = "expired"
	var m := Market.new()
	m.setup(hash([run_seed, day, "market"]), prices, unlocked(), paper, cash, 2.0 if "pool" in owned else 1.0)
	return m


func max_leverage() -> float:
	if "options" in owned: return 10.0
	if "margin" in owned: return 5.0
	return 2.0 if day >= 2 or path == "straight" else 1.0


func can_short() -> bool:
	return day >= 3 or path == "straight"


## FINRA's pattern-day-trader rule: under $25,000, three public round trips in five days.
func public_trades_left(equity: float) -> int:
	if equity >= PDT_FLOOR: return 99
	var recent := day_trades.filter(func(d: int) -> bool: return d > day - 5).size()
	return maxi(0, 3 - recent)


func settle_market(m: Market) -> void:
	prices = m.prices()
	cash = m.cash
	interest = m.borrowed * 0.015
	var public_count := 0
	var by_tip := {}
	for t: Dictionary in unlocked(): by_tip[t.id] = t
	var hot := 0.0
	var insider := false
	for p: Dictionary in m.done:
		stats.trades += 1
		stats.earned += p.pnl
		stats.best = maxf(stats.best, p.pnl)
		stats.worst = minf(stats.worst, p.pnl)
		if not p.insider:
			stats.public += 1
			day_trades.append(day)
			if p.notional >= maxf(500.0, day_start_cash * 0.04): public_count += 1
			if p.pnl <= -day_start_cash * 0.004:
				heat = maxf(0.0, heat - 2.5)
				report.append({"k": "heat", "v": -2.5, "t": "Lost money on %s like an amateur" % p.ticker})
			continue
		var t: Dictionary = by_tip[p.tip]
		insider = true
		insider_trades += 1
		var r := Heat.insider_trade(p, t, m.cap_for(t), streak, last_sector == t.sector, "scrambler" in owned)
		hot += r[0]
		report.append({"k": "heat", "v": r[0], "t": r[1]})
		streak = streak + 1 if p.pnl > 0.0 else 0
		last_sector = t.sector
		t.traded = true
		if p.pnl > 0.0:
			trust = minf(100.0, trust + 2.0)
			var due: float = p.pnl * float(Db.informants[t.source].cut)
			bribes.append({"source": t.source, "amount": snappedf(due, 1.0), "tip": t.id})
	if hot > 0.0 and public_count > 0:
		var cut := hot * (1.0 - Heat.cover_factor(public_count))
		hot -= cut
		report.append({"k": "heat", "v": -snappedf(cut, 0.1), "t": "%d ordinary trade%s for cover" % [public_count, "" if public_count == 1 else "s"]})
	heat += hot
	if insider: last_insider_day = day
	for t: Dictionary in unlocked():
		var ev: Dictionary = m.stocks[t.company].event
		var line := "REF %s %s: " % [t.id, t.company]
		if t.kind == "legit": line += "genuine. Moved %+.0f%%." % (ev.move * 100.0) if ev.hit else "genuine, but it went the other way."
		elif t.kind == "sting": line += "PLANTED: %s." % Tips.FLAW_TEXT[t.flaw]
		else: line += "FORGED: %s." % Tips.FLAW_TEXT[t.flaw]
		if t.kind != "legit": trust = maxf(0.0, trust - (3.0 if t.kind == "forged" else 7.0))
		report.append({"k": "tip", "v": 1 if t.kind == "legit" else -1, "t": line})
	for t: Dictionary in tips:
		if t.status == "expired" and t.kind == "legit":
			report.append({"k": "tip", "v": 0, "t": "REF %s %s: genuine. You never got to it." % [t.id, t.company]})
	# how the newspaper did, for anyone who traded on it
	var public_ids: Array = m.done.filter(func(p: Dictionary) -> bool: return not p.insider).map(func(p: Dictionary) -> String: return p.ticker)
	for h: Dictionary in paper:
		if path == "syndicate" and not h.c in public_ids: continue
		var ch: float = m.change(h.c) * 100.0
		report.append({"k": "tip", "v": 1 if h.real else 0, "t": "Courier on %s: %s %+.1f%%." % [h.c, "the story held." if h.real else "already in the price.", ch]})
	pending = pending.filter(func(t: Dictionary) -> bool: return int(t.due) > day)
	changed.emit()


# ================================================================ ledger
func fees() -> Array:
	var out := [{"t": "Rent", "v": RENT}, {"t": "Terminal & data", "v": DATA_FEE}]
	if interest >= 1.0: out.append({"t": "Margin interest", "v": snappedf(interest, 1.0)})
	for id: String in owned:
		if Db.upgrade[id].has("fee"): out.append({"t": Db.upgrade[id].name, "v": float(Db.upgrade[id].fee)})
	return out


func fees_total() -> float:
	var s := 0.0
	for f: Dictionary in fees(): s += f.v
	return s


## paid: Array of bribe indices honoured. repay: sent to Brandt. Ends the day or the run.
func settle_ledger(paid: Array, repay: float) -> void:
	cash -= fees_total()
	for i in bribes.size():
		var b: Dictionary = bribes[i]
		if i in paid:
			cash -= b.amount
			stats.bribes += b.amount
			if int(grudges.get(b.source, 0)) > 0: grudges[b.source] -= 1
		else:
			grudges[b.source] = int(grudges.get(b.source, 0)) + 1
			stats.stiffed += 1
			heat += 4.0
			trust = maxf(0.0, trust - 2.0)
			report.append({"k": "heat", "v": 4.0, "t": "%s was not paid, and is talking" % b.source})
	repay = clampf(repay, 0.0, minf(debt, maxf(0.0, cash)))
	cash -= repay
	debt -= repay
	if debt < 1.0: debt = 0.0
	if cash < 0.0:
		finish("margin")
		return
	var cool := Heat.nightly(last_insider_day == day, "vanya" in owned)
	if heat >= Heat.RAID:
		finish("scapegoat")
		return
	heat = maxf(0.0, heat - cool)
	if debt <= 0.0 and act == 1:
		if insider_trades == 0:
			finish("clean")
			return
		act = 2
		flags.paid_day = day
		flags.jury = mini(day + 18, 45)
		flags.fresh_act2 = true
	elif act == 1 and day >= deadline:
		finish("terminated")
	elif act == 2 and day >= int(flags.jury):
		finish("scapegoat")
	changed.emit()


func finish(e: String) -> void:
	ending = e
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	changed.emit()


# ================================================================ evening
func can_buy(u: Dictionary) -> String:
	if u.id in owned: return "OWNED"
	if path == "straight" and not u.get("honest", false): return "HIDDEN"
	if u.has("act") and act < int(u.act): return "HIDDEN"
	if u.has("needs") and not u.needs in owned: return "HIDDEN"
	if u.has("trust") and trust < float(u.trust) and path == "syndicate": return "TRUST"
	if cash < u.cost: return "FUNDS"
	return ""


func buy(id: String) -> bool:
	var u: Dictionary = Db.upgrade[id]
	if can_buy(u) != "": return false
	cash -= u.cost
	owned.append(id)
	if u.has("informant"): sources.append(u.informant)
	changed.emit()
	return true


# ================================================================ save
func save() -> void:
	var d := {"v": 1}
	for k: String in SAVED: d[k] = get(k)
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f: f.store_var(d)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE)


## Saves are written in the evening; loading wakes you on the following morning.
func load_run() -> bool:
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null: return false
	var d: Variant = f.get_var()
	if not d is Dictionary or d.get("v", 0) != 1: return false
	for k: String in SAVED:
		if d.has(k): set(k, d[k])
	next_day()
	return true
