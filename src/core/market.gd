class_name Market
extends RefCounted
## One live trading session, 09:30 to 16:00, stepped a minute at a time.
## Insider news and the morning paper both land here as price events. Positions are opened and closed
## against the moving price, so the only fixed thing is the news; what you make of it is up to you.

signal news(ticker: String, text: String, dir: int, tip_id: String)
signal closed(pos: Dictionary)
signal margin_call(pos: Dictionary)

const OPEN := 570
const MINUTES := 390
const VOL := 0.0011
const FEE := 0.002
const MAINTENANCE := 0.2      # share of your stake left when the broker pulls the plug
const NEWS_LEN := 18

var minute := 0
var cash := 0.0
var stocks := {}              # ticker -> {price, open, hist, drift, event}
var positions := {}           # ticker -> position
var done: Array = []          # closed positions
var borrowed := 0.0           # most margin in use at any moment today, for tonight's interest
var pool := 1.0
var rng := RandomNumberGenerator.new()


## tips: unlocked tips for today. paper: [{c, d, true}] from the morning headlines.
func setup(day_seed: int, prices: Dictionary, tips: Array, paper: Array, start_cash: float, pool_mult := 1.0) -> void:
	rng.seed = day_seed
	cash = start_cash
	pool = pool_mult
	for c: Dictionary in Db.companies:
		var p: float = prices.get(c.id, c.price)
		stocks[c.id] = {"price": p, "open": p, "hist": PackedFloat32Array([p]), "drift": rng.randfn(0.0, 0.006) / MINUTES, "event": {}, "vol": VOL * rng.randf_range(0.7, 1.4)}
	for h: Dictionary in paper:
		var total: float = (rng.randf_range(0.05, 0.12) if h.real else -rng.randf_range(0.0, 0.03)) * h.d
		stocks[h.c].drift = total / MINUTES
	for t: Dictionary in tips:
		stocks[t.company].event = event_for(t)


## Decide, from the packet's own dice, what the news will do. Being thorough makes a real tip surer.
static func event_for(t: Dictionary) -> Dictionary:
	var hit: bool
	var move: float = t.move
	var dir: int = t.dir
	match t.kind:
		"legit": hit = t.roll < t.odds
		"sting": hit = t.roll < 0.5
		_: hit = t.roll < 0.15
	if not hit:
		if t.kind == "legit":      # real source, wrong outcome
			move *= 0.55
		dir = -dir
	return {"at": t.news, "move": move * dir, "hit": hit, "tip": t.id, "fired": false}


func over() -> bool:
	return minute >= MINUTES


func step() -> void:
	if over(): return
	minute += 1
	for id: String in stocks:
		var s: Dictionary = stocks[id]
		var r: float = s.drift + rng.randfn(0.0, s.vol)
		var ev: Dictionary = s.event
		if not ev.is_empty():
			var k: int = minute - int(ev.at)
			if k == 0:
				ev.fired = true
				news.emit(id, _news_text(ev), signi(int(signf(ev.move))), ev.tip)
			if k >= 0 and k < NEWS_LEN:
				# front-loaded, violent, and it always lands on the full move
				var w := (NEWS_LEN - k) / (NEWS_LEN * (NEWS_LEN + 1) / 2.0)
				var chop := rng.randfn(0.0, absf(ev.move) * 0.11) * (1.0 - float(k) / NEWS_LEN)
				r = log(1.0 + ev.move) * w + chop - float(ev.get("chop", 0.0))
				ev.chop = chop
			elif k == NEWS_LEN:
				r -= float(ev.get("chop", 0.0))
			elif k > NEWS_LEN:
				r -= ev.move * 0.00035      # the crowd slowly takes some of it back
		s.price = maxf(0.05, s.price * exp(r))
		s.hist.append(s.price)
	for id: String in positions.keys():
		var p: Dictionary = positions[id]
		if p.stake + pnl(p) <= p.stake * MAINTENANCE:
			p.liquidated = true
			margin_call.emit(p)
			close(id)
	if over():
		for id: String in positions.keys(): close(id)


func _news_text(ev: Dictionary) -> String:
	return "" if ev.is_empty() else ("CONFIRMED" if ev.hit else "REVERSAL")


func price(id: String) -> float:
	return stocks[id].price


func change(id: String) -> float:
	return stocks[id].price / stocks[id].open - 1.0


func pnl(p: Dictionary) -> float:
	return p.notional * p.dir * (stocks[p.ticker].price / p.entry - 1.0) - p.fee


func equity() -> float:
	var e := cash
	for id: String in positions: e += positions[id].stake + pnl(positions[id])
	return e


## Largest position the market will absorb in this stock.
func cap_for(tip: Dictionary) -> float:
	return 2_000_000.0 if tip.is_empty() else tip.cap * pool


func open(id: String, dir: int, stake: float, lev: float, tip: Dictionary = {}) -> Dictionary:
	if over() or positions.has(id) or stake < 50.0 or stake > cash + 0.01: return {}
	var notional := minf(stake * lev, cap_for(tip))
	stake = notional / lev      # hitting the size cap frees cash, it does not change your leverage
	cash -= stake
	var p := {"ticker": id, "dir": dir, "stake": stake, "lev": lev, "notional": notional, "entry": stocks[id].price, "at": minute,
		"fee": notional * FEE, "tip": tip.get("id", ""), "insider": not tip.is_empty(), "liquidated": false}
	positions[id] = p
	var b := 0.0
	for k: String in positions: b += positions[k].notional - positions[k].stake
	borrowed = maxf(borrowed, b)
	return p


func close(id: String) -> Dictionary:
	if not positions.has(id): return {}
	var p: Dictionary = positions[id]
	p.pnl = pnl(p)
	p.exit = stocks[id].price
	p.exit_at = minute
	cash += p.stake + p.pnl
	positions.erase(id)
	done.append(p)
	closed.emit(p)
	return p


func prices() -> Dictionary:
	var out := {}
	for id: String in stocks: out[id] = clampf(stocks[id].price, 1.0, 400.0)
	return out
