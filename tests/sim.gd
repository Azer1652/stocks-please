extends Node
## Simulated players, for balance.   godot --headless res://tests/sim.tscn -- <policy> <runs>
## They only see what a player sees: Tips.audit() reads the printed page, never tip.kind.

const P := {
	# eye: chance to notice each lie. stake: share of cash per trade. cover: decoy public trades a day.
	"careful": {"eye": 0.97, "stake": 0.5, "lev": 5.0, "cover": 2, "bribe": true, "lead": 100, "shop": true, "rest": 62.0},
	"timid": {"eye": 0.97, "stake": 0.5, "lev": 2.0, "cover": 1, "bribe": true, "lead": 60, "shop": true, "rest": 62.0},
	"average": {"eye": 0.85, "stake": 0.5, "lev": 5.0, "cover": 1, "bribe": true, "lead": 60, "shop": true, "rest": 70.0},
	"greedy": {"eye": 0.95, "stake": 1.0, "lev": 10.0, "cover": 0, "bribe": false, "lead": 15, "shop": true, "rest": 999.0},
	"sloppy": {"eye": 0.5, "stake": 0.5, "lev": 2.0, "cover": 0, "bribe": true, "lead": 60, "shop": true, "rest": 999.0},
	"blind": {"eye": 0.0, "stake": 0.5, "lev": 2.0, "cover": 0, "bribe": true, "lead": 60, "shop": false, "rest": 999.0},
	"shredder": {"eye": 1.0, "stake": 0.0, "lev": 1.0, "cover": 0, "bribe": true, "lead": 60, "shop": false, "rest": 0.0},
	"honest": {"eye": 1.0, "stake": 0.9, "lev": 5.0, "cover": 0, "bribe": true, "lead": 60, "shop": true, "rest": 0.0, "read": 0.95},
	"honest_lazy": {"eye": 1.0, "stake": 0.6, "lev": 2.0, "cover": 0, "bribe": true, "lead": 60, "shop": false, "rest": 0.0, "read": 0.7},
	"kingpin": {"eye": 0.97, "stake": 0.6, "lev": 5.0, "cover": 3, "bribe": true, "lead": 100, "shop": true, "rest": 60.0, "act2": true},
}
const WISH := ["alarm", "modem", "margin", "scrambler", "gumshoe", "wire", "vanya", "coffee", "null", "pool", "quartz", "options"]


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var who: String = a[0] if a.size() > 0 else "careful"
	var runs := int(a[1]) if a.size() > 1 else 20
	var ends := {}
	var days: Array = []
	var worths := {5: [], 10: [], 15: [], 20: [], 25: []}
	var heats := {5: [], 10: [], 15: [], 20: [], 25: []}
	for k in runs:
		var r := _run(P[who], k + 1, worths, heats)
		ends[r.e] = ends.get(r.e, 0) + 1
		days.append(r.d)
	days.sort()
	var line := "%-12s %s  median day %d" % [who, ends, days[days.size() / 2]]
	for d: int in worths:
		if worths[d].size() > 0:
			worths[d].sort()
			heats[d].sort()
			line += "  | d%d %s h%d" % [d, Cal.cash(worths[d][worths[d].size() / 2]), heats[d][heats[d].size() / 2]]
	print(line)
	get_tree().quit()


func _run(p: Dictionary, sd: int, worths: Dictionary, heats: Dictionary) -> Dictionary:
	var g := Game
	var r := RandomNumberGenerator.new()
	r.seed = sd * 31
	g.begin("straight" if p.has("read") else "syndicate", sd)
	while g.ending == "" and g.day < 60:
		# morning
		var resting: bool = g.heat > p.rest
		for t: Dictionary in g.tips:
			if g.time > 545.0: break
			g.pull()
			g.spend(38.0)      # a packet takes about this long, reading included
			var bad := Tips.audit(t, g.day, g.order)
			if not bad.is_empty() and r.randf() < p.eye: g.shred(t, Tips.FLAW_FIELDS[bad[0]][0] if r.randf() < 0.8 else "")
			elif p.stake == 0.0: g.shred(t)
			else:
				for c: String in t.checks: t.checks[c] = r.randf() < 0.5 + p.eye * 0.5
				g.feed(t)
		if g.note.get("status", "") == "open": g.file_note(false)
		# market
		var m := g.open_market()
		var plan := {}
		for t: Dictionary in g.unlocked():
			if resting: continue
			plan[t.company] = {"t": t, "in": maxi(1, int(t.window[0]) - r.randi_range(0, int(p.lead))), "held": 0}
		var public := 0
		for h: Dictionary in g.paper:
			if not p.has("read"): continue
			if g.public_trades_left(m.cash) - public <= 0: break
			var right: bool = r.randf() < p.read
			m.open(h.c, h.d if right else -h.d, m.cash * p.stake / 2.0, minf(p.lev, g.max_leverage()))
			public += 1
		for i in int(p.cover):
			if g.public_trades_left(m.cash) - public <= 0: break
			m.open(["MICRO", "STRV", "GLDC"][i], 1, maxf(500.0, m.cash * 0.045), 1.0)
			public += 1
		while not m.over():
			m.step()
			for id: String in plan:
				var q: Dictionary = plan[id]
				if m.minute == q.in: m.open(id, q.t.dir, m.cash * p.stake, minf(p.lev * (2.0 if g.act == 2 else 1.0), g.max_leverage()), q.t)
				if m.positions.has(id):
					var ev: Dictionary = m.stocks[id].event
					if ev.fired:
						q.held += 1
						var win: bool = m.pnl(m.positions[id]) > 0.0
						if (win and q.held > 17) or (not win and q.held > 5): m.close(id)
		g.settle_market(m)
		# ledger
		var pay: Array = range(g.bribes.size()) if p.bribe else []
		var left := g.cash - g.fees_total()
		for b: Dictionary in g.bribes: left -= b.amount if p.bribe else 0.0
		var repay := 0.0
		if g.act == 1:
			if left > g.debt + 30000.0: repay = g.debt
			elif g.day >= g.deadline - 1: repay = maxf(0.0, left - (0.0 if g.day >= g.deadline else 30000.0))
			elif g.day == 14 and g.path == "syndicate" and left > 160000.0: repay = 100001.0
		if worths.has(g.day):
			worths[g.day].append(g.cash + (2e6 - g.debt if g.path == "syndicate" else 4e5 - g.debt))
			heats[g.day].append(g.heat)
		g.settle_ledger(pay, repay)
		if g.ending != "": break
		if g.act == 2 and not p.has("act2"): return {"e": "PAID", "d": g.day}
		# night
		for msg: Dictionary in Evening.begin_night():
			if not msg.has("choices"): continue
			var pick: String = {"audit": "comply", "wire": "no", "double": "pay", "rival": "ignore", "act2": "stay", "kingpin": "go", "coat": "yes", "tempt": "no"}[msg.id]
			Evening.choose(msg.id, pick)
		if g.ending != "": break
		if p.shop:
			for u: String in WISH + (["shell"] if g.act == 2 else []):
				var up: Dictionary = Db.upgrade[u]
				if g.can_buy(up) == "" and up.cost < g.cash * (0.35 if g.act == 1 else 0.5): g.buy(u)
		g.next_day()
	return {"e": g.ending, "d": g.day}
