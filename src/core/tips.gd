class_name Tips
## Builds each morning's packets and judges what the player does with them.
## A tip is a plain Dictionary so it can be saved, tested and simulated without any scene.
## Invariant (checked by the tests): a forged packet breaks exactly one rule that is already in the
## rulebook that day, and a real packet breaks none.

const LOOKALIKE := {"O": "0", "I": "1", "S": "5", "B": "8", "Z": "2", "G": "6"}

## Which marks of the red pen count as finding each lie.
const FLAW_FIELDS := {
	"ticker": ["fax.ticker"], "name": ["fax.company"], "stale": ["fax.sent"], "weekend": ["fax.due"],
	"direction": ["fax.action", "fax.event", "memo.body", "memo.subject"],
	"signature": ["memo.sig"], "resigned": ["memo.officer", "memo.sig"],
	"faxno": ["fax.number", "fax.source"], "prefix": ["fax.number", "fax.source"],
	"address": ["memo.address"], "logo": ["memo.logo"],
	"nomark": ["memo.mark"], "wrongmark": ["memo.mark"], "seal": ["memo.mark"],
	"micro": ["memo.micro"], "sum": ["sheet.total", "sheet.rows"],
	"burned": ["fax.source"], "banned": ["fax.company", "fax.ticker"],
}

const FLAW_TEXT := {
	"ticker": "the ticker was misspelt", "name": "the company name was misspelt", "stale": "it was days old",
	"weekend": "the news was due on a weekend", "direction": "the memo said the opposite",
	"signature": "the signature was forged", "resigned": "the signatory had already left",
	"faxno": "it came from the wrong number", "prefix": "it came from a 202 number", "address": "the letterhead address was wrong",
	"logo": "the emblem was out of date", "nomark": "there was no watermark", "wrongmark": "it had the wrong watermark",
	"seal": "it had the Division's seal under UV", "micro": "the microprint was wrong", "sum": "the figures did not add up",
	"burned": "that source was burned", "banned": "that sector was off limits",
}

const TIERS := {
	1: {"cap": 100_000.0, "lo": 0.20, "hi": 0.40, "label": "PENNY"},
	2: {"cap": 900_000.0, "lo": 0.16, "hi": 0.30, "label": "MID CAP"},
	3: {"cap": 6_000_000.0, "lo": 0.10, "hi": 0.20, "label": "MACRO"},
	4: {"cap": 90_000_000.0, "lo": 0.10, "hi": 0.20, "label": "INNER CIRCLE"},
}


## ctx: day, act, trust, sources (Array of ids), grudges (id -> int), order (Dictionary), serial
static func generate(ctx: Dictionary, rng: RandomNumberGenerator) -> Array:
	var day: int = ctx.day
	var n := 2 if day == 1 else 3
	if day >= 5: n += rng.randi_range(0, 1)
	if day >= 12: n += rng.randi_range(0, 1)
	var kinds: Array = []
	for i in n:
		var sting: float = clampf((day - 9) * 0.02 + 0.06, 0.0, 0.2) if Db.rule_active("STING", day) else 0.0
		var roll := rng.randf()
		kinds.append("sting" if roll < sting else ("forged" if roll < sting + 0.37 else "legit"))
	# never a hopeless morning, never a free one
	if not kinds.has("legit"): kinds[rng.randi() % n] = "legit"
	if kinds.count("legit") == n: kinds[rng.randi() % n] = "forged"
	if day == 1: kinds = ["forged", "legit"]
	var out: Array = []
	var used := {}
	var number := int(ctx.serial) + 100
	for i in n:
		var tip := make(ctx, kinds[i], used, rng)
		tip.id = "%04d" % number
		number += rng.randi_range(1, 3)
		used[tip.company] = true
		out.append(tip)
	if day > 1: _shuffle(out, rng)
	return out


static func make(ctx: Dictionary, kind: String, used: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var day: int = ctx.day
	var order: Dictionary = ctx.get("order", {})
	var sources: Array = ctx.sources.filter(func(s: String) -> bool: return s != order.get("source", ""))
	var source: String = sources[rng.randi() % sources.size()]
	# a stiffed source sells us out
	if kind == "legit" and int(ctx.grudges.get(source, 0)) >= 2 and Db.rule_active("STING", day) and rng.randf() < 0.5:
		kind = "sting"
	var inf: Dictionary = Db.informants[source]
	var pool: Array = Db.companies.filter(func(c: Dictionary) -> bool:
		return inf.sectors.has(c.sector) and not used.has(c.id) and c.sector != order.get("sector", ""))
	if pool.is_empty():
		pool = Db.companies.filter(func(c: Dictionary) -> bool: return not used.has(c.id) and c.sector != order.get("sector", "") and c.sector != "BANK")
		for s: String in ctx.sources:
			if Db.informants[s].sectors.any(func(x: String) -> bool: return pool.any(func(c: Dictionary) -> bool: return c.sector == x)) and s != order.get("source", ""):
				source = s
				break
		inf = Db.informants[source]
		pool = pool.filter(func(c: Dictionary) -> bool: return inf.sectors.has(c.sector))
	var co: Dictionary = pool[rng.randi() % pool.size()]
	var topics: Array = Db.events[co.sector]
	var topic: Dictionary = topics[rng.randi() % topics.size()]
	var names: Array = Db.events.names[co.sector]
	var x: String = names[rng.randi() % names.size()]
	var dir := 1 if day < 3 or rng.randf() < 0.55 else -1
	var side: Array = topic.good if dir > 0 else topic.bad
	var due := day
	if day >= 4 and rng.randf() < 0.3: due = day + rng.randi_range(1, 2)
	var off := rng.randi_range(0, 1)
	var who: Dictionary = Db.officer(co.id, off)
	var tier := _tier(ctx, co.sector, rng)
	var lines: Array = inf.lines
	var tip := {
		"id": "0000", "day": day, "company": co.id, "sector": co.sector, "source": source, "kind": kind, "flaw": "",
		"dir": dir, "due": due, "tier": tier, "move": rng.randf_range(TIERS[tier].lo, TIERS[tier].hi), "cap": TIERS[tier].cap,
		"news": rng.randi_range(75, 330), "roll": rng.randf(), "status": "queued", "docs": ["fax"], "torn": false,
		"checks": {"registry": false, "officer": false, "uv": false, "micro": false},
		"fax": {
			"sent": Cal.full(day - rng.randi_range(0, 1 if day > 1 else 0)), "number": inf.fax, "source": source, "company": co.name, "ticker": co.id,
			"event": String(side[0]).format({"X": x}), "due": Cal.short(due), "action": dir, "line": lines[rng.randi() % lines.size()],
		},
	}
	if Db.rule_active("MEMO", day):
		tip.docs.append("memo")
		tip.memo = {
			"name": co.name, "address": co.address, "logo": 0, "date": Cal.full(day - rng.randi_range(0, 2)),
			"subject": String(topic.subject).format({"X": x}), "body": String(side[1]).format({"X": x}),
			"officer": who.name, "title": who.title, "sig": "%s:%d" % [co.id, off], "sigvar": 0,
			"mark": co.sector, "micro": co.id,
		}
		if day >= 16 and (inf.get("torn", false) or rng.randf() < 0.18): tip.torn = true
	if Db.rule_active("SUMS", day) and rng.randf() < 0.5:
		_add_sheet(tip, rng)
	match kind:
		"forged": _forge(tip, ctx, rng)
		"sting": _sting(tip, day, rng)
	return tip


static func _tier(ctx: Dictionary, sector: String, rng: RandomNumberGenerator) -> int:
	if int(ctx.act) >= 2 and rng.randf() < 0.55: return 4
	if sector == "BANK": return 3
	var day: int = ctx.day
	if day >= 16 and float(ctx.trust) >= 50.0 and rng.randf() < 0.25: return 3
	if day >= 7 and float(ctx.trust) >= 38.0 and rng.randf() < clampf(0.35 + (day - 7) * 0.05, 0.0, 0.85): return 2
	return 1


static func _add_sheet(tip: Dictionary, rng: RandomNumberGenerator) -> void:
	var labels := ["Northern", "Southern", "Overseas", "Licences", "Services", "Sundries"]
	_shuffle(labels, rng)
	var rows: Array = []
	var total := 0
	for i in 4:
		var v := rng.randi_range(12, 480)
		rows.append([labels[i], v])
		total += v
	tip.sheet = {"rows": rows, "total": total}
	tip.docs.append("sheet")


static func _forge(tip: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var day: int = ctx.day
	var order: Dictionary = ctx.get("order", {})
	var bag: Array = []
	for r: Dictionary in Db.rules_on(day):
		if r.id == "STING": continue
		var age := day - int(r.day)
		for f: String in r.flaws:
			for k in (4 if age <= 1 else (2 if age <= 4 else 1)): bag.append(f)
	if order.has("source"): for k in 5: bag.append("burned")
	if order.has("sector"): for k in 5: bag.append("banned")
	if day == 1: bag = ["ticker"]
	apply_flaw(tip, bag[rng.randi() % bag.size()], order, rng)


static func _sting(tip: Dictionary, day: int, rng: RandomNumberGenerator) -> void:
	var bag := ["seal", "seal", "prefix"]
	if Db.rule_active("MICRO", day): bag.append("micro")
	apply_flaw(tip, bag[rng.randi() % bag.size()], {}, rng)


static func apply_flaw(tip: Dictionary, flaw: String, order: Dictionary, rng: RandomNumberGenerator) -> void:
	var day: int = tip.day
	var co: Dictionary = Db.by_id[tip.company]
	tip.flaw = flaw
	match flaw:
		"ticker": tip.fax.ticker = spoof(co.id, rng)
		"name": tip.fax.company = misspell(co.name, rng)
		"stale": tip.fax.sent = Cal.full(day - rng.randi_range(3, 5))
		"weekend": tip.fax.due = Cal.weekend(day, rng.randf() < 0.4)
		"direction":
			var t := _topic_of(tip)
			var other: Array = t.topic.bad if tip.dir > 0 else t.topic.good
			tip.memo.body = String(other[1]).format({"X": t.x})
		"signature": tip.memo.sigvar = 1 if day < 9 else rng.randi_range(1, 2)
		"resigned":
			tip.memo.officer = co.former.name
			tip.memo.title = co.former.title
			tip.memo.sig = co.id + ":2"
		"faxno": tip.fax.number = _other_number(tip.fax.number, rng)
		"prefix": tip.fax.number = "202-%04d" % rng.randi_range(100, 999)
		"address":
			var o: Dictionary = co
			while o.id == co.id: o = Db.companies[rng.randi() % Db.companies.size()]
			tip.memo.address = o.address if rng.randf() < 0.5 else _other_street(co.address, rng)
		"logo": tip.memo.logo = 1
		"nomark": tip.memo.mark = ""
		"wrongmark":
			while tip.memo.mark == co.sector: tip.memo.mark = Db.SECTORS[rng.randi() % 6]
		"seal": tip.memo.mark = "SEAL"
		"micro":
			var o: Dictionary = co
			while o.id == co.id: o = Db.companies[rng.randi() % Db.companies.size()]
			tip.memo.micro = "SPECIMEN" if tip.kind == "sting" else (o.id if rng.randf() < 0.5 else "VOID")
		"sum":
			if not tip.has("sheet"): _add_sheet(tip, rng)
			tip.sheet.total += [-90, -30, -10, 10, 20, 100][rng.randi() % 6]
		"burned":
			tip.source = order.source
			tip.fax.source = order.source
			tip.fax.number = Db.informants[order.source].fax
			tip.fax.line = Db.informants[order.source].lines[rng.randi() % Db.informants[order.source].lines.size()]
		"banned":
			var pool: Array = Db.companies.filter(func(c: Dictionary) -> bool: return c.sector == order.sector)
			var c2: Dictionary = pool[rng.randi() % pool.size()]
			var src: String = tip.source
			for id: String in Db.informants:
				if Db.informants[id].sectors.has(order.sector) and id != order.get("source", "") and Db.informants[id].start: src = id
			_retarget(tip, c2, src, rng)


## Rebuild a tip around another company, keeping it internally consistent.
static func _retarget(tip: Dictionary, co: Dictionary, src: String, rng: RandomNumberGenerator) -> void:
	var topics: Array = Db.events[co.sector]
	var topic: Dictionary = topics[rng.randi() % topics.size()]
	var x: String = Db.events.names[co.sector][rng.randi() % Db.events.names[co.sector].size()]
	var side: Array = topic.good if tip.dir > 0 else topic.bad
	tip.company = co.id
	tip.sector = co.sector
	tip.source = src
	tip.fax.source = src
	tip.fax.number = Db.informants[src].fax
	tip.fax.company = co.name
	tip.fax.ticker = co.id
	tip.fax.event = String(side[0]).format({"X": x})
	if tip.has("memo"):
		tip.memo.merge({"name": co.name, "address": co.address, "subject": String(topic.subject).format({"X": x}), "body": String(side[1]).format({"X": x}),
			"officer": co.officers[0].name, "title": co.officers[0].title, "sig": co.id + ":0", "mark": co.sector, "micro": co.id}, true)


static func _topic_of(tip: Dictionary) -> Dictionary:
	for t: Dictionary in Db.events[tip.sector]:
		for x: String in Db.events.names[tip.sector]:
			for side: Array in [t.good, t.bad]:
				if String(side[0]).format({"X": x}) == tip.fax.event and String(side[1]).format({"X": x}) == tip.memo.body: return {"topic": t, "x": x}
	return {"topic": Db.events[tip.sector][0], "x": Db.events.names[tip.sector][0]}


static func spoof(tk: String, rng: RandomNumberGenerator) -> String:
	var opts: Array = []
	for i in tk.length():
		if LOOKALIKE.has(tk[i]): opts.append(tk.left(i) + LOOKALIKE[tk[i]] + tk.substr(i + 1))
	for i in range(1, tk.length() - 1):
		if tk[i] != tk[i + 1]: opts.append(tk.left(i) + tk[i + 1] + tk[i] + tk.substr(i + 2))
	opts = opts.filter(func(o: String) -> bool: return not Db.by_id.has(o))
	return opts[rng.randi() % opts.size()]


static func misspell(n: String, rng: RandomNumberGenerator) -> String:
	const V := "aeiou"
	var spots: Array = []
	for i in range(1, n.length()):
		if V.contains(n[i]): spots.append(i)
	var i: int = spots[rng.randi() % spots.size()]
	var c := n[i]
	while c == n[i]: c = V[rng.randi() % 5]
	return n.left(i) + c + n.substr(i + 1)


static func _other_number(num: String, rng: RandomNumberGenerator) -> String:
	var known := {}
	for id: String in Db.informants: known[Db.informants[id].fax] = true
	var out := num
	while known.has(out): out = "555-01%02d" % rng.randi_range(2, 98)
	return out


static func _other_street(a: String, rng: RandomNumberGenerator) -> String:
	var re := RegEx.create_from_string("\\d+")
	var m := re.search(a)
	if m == null: return "PO Box %d" % rng.randi_range(100, 900)
	var v := int(m.get_string())
	var nv := v
	while nv == v or nv < 1: nv = v + rng.randi_range(-9, 40)
	return a.left(m.get_start()) + str(nv) + a.substr(m.get_end())


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


# ---------------------------------------------------------------- judging

## Re-derives every broken rule from what is printed, without looking at tip.flaw. Used by tests and
## the simulated players, and proof that each forgery can be caught from the page.
static func audit(tip: Dictionary, day: int, order: Dictionary) -> Array:
	var bad: Array = []
	var fax: Dictionary = tip.fax
	var co: Dictionary = {}
	for c: Dictionary in Db.companies:
		if c.id == fax.ticker or c.name == fax.company: co = c
	if co.is_empty() or co.id != fax.ticker: bad.append("ticker")
	if co.is_empty() or co.name != fax.company: bad.append("name")
	var fresh := false
	for k in 3: fresh = fresh or fax.sent == Cal.full(day - k)
	if Db.rule_active("FRESH", day) and not fresh: bad.append("stale")
	if fax.due.begins_with("SAT") or fax.due.begins_with("SUN"): bad.append("weekend")
	if fax.number.begins_with("202"): bad.append("prefix")
	elif fax.number != Db.informants[fax.source].fax: bad.append("faxno")
	if order.get("source", "") == fax.source: bad.append("burned")
	if not co.is_empty() and order.get("sector", "") == co.sector: bad.append("banned")
	if tip.has("memo") and not co.is_empty():
		var m: Dictionary = tip.memo
		var good := false
		for t: Dictionary in Db.events[co.sector]:
			for x: String in Db.events.names[co.sector]:
				if String(t.good[1]).format({"X": x}) == m.body: good = true
		if good != (fax.action > 0): bad.append("direction")
		if m.officer == co.former.name: bad.append("resigned")
		if m.sigvar != 0: bad.append("signature")
		if m.address != co.address: bad.append("address")
		if m.logo != 0: bad.append("logo")
		if m.mark == "SEAL": bad.append("seal")
		elif m.mark == "": bad.append("nomark")
		elif m.mark != co.sector: bad.append("wrongmark")
		if m.micro != co.id: bad.append("micro")
	if tip.has("sheet"):
		var sum := 0
		for r: Array in tip.sheet.rows: sum += int(r[1])
		if sum != int(tip.sheet.total): bad.append("sum")
	return bad


## Which hands-on checks are possible for this packet today, and how many were done (0..1).
static func thoroughness(tip: Dictionary, day: int) -> float:
	var need := ["registry"]
	if tip.has("memo"):
		if Db.rule_active("OFFICER", day): need.append("officer")
		if Db.rule_active("UV", day): need.append("uv")
		if Db.rule_active("MICRO", day): need.append("micro")
	var done := 0
	for n: String in need:
		if tip.checks[n]: done += 1
	return float(done) / need.size()


static func caught(tip: Dictionary, field: String) -> bool:
	return tip.flaw != "" and FLAW_FIELDS[tip.flaw].has(field)
