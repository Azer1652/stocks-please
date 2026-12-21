class_name Heat
## What the Enforcement Division notices. Pure functions so the end-of-day report can itemise them.

const LETTER := 30.0
const AUDIT := 55.0
const WATCHED := 75.0
const RAID := 100.0


static func band(h: float) -> String:
	if h >= WATCHED: return "WATCHED"
	if h >= AUDIT: return "SUSPECTED"
	if h >= LETTER: return "NOTICED"
	return "UNKNOWN"


## Returns [amount, reason] for one closed trade made on a tip.
static func insider_trade(p: Dictionary, tip: Dictionary, cap: float, streak: int, same_sector: bool, scrambled: bool) -> Array:
	var size := clampf(p.notional / cap, 0.08, 1.0)
	var h := 2.2 + 4.8 * size
	var why := "Traded %s" % p.ticker
	var lead: int = int(tip.news) - int(p.at)
	if lead <= 0:
		h *= 0.4
		why += " after the news"
	elif lead < 30:
		h *= 1.5
		why += " %d min before the news" % lead
	elif lead < 90:
		h *= 1.1
		why += " just before the news"
	else:
		h *= 0.75
		why += " hours early"
	h *= 1.0 + 0.10 * (p.lev - 1.0)
	if p.lev >= 3.0: why += ", %dx" % roundi(p.lev)
	if p.pnl <= 0.0:
		h *= 0.3
		why += ", at a loss"
	if same_sector and p.pnl > 0.0: h += 1.5
	if streak >= 3 and p.pnl > 0.0: h += 1.0
	if scrambled: h *= 0.75
	if tip.kind == "sting":
		h = maxf(h, 0.0) + 34.0
		why = "%s was a trap. They watched you do it" % p.ticker
	return [snappedf(h, 0.1), why]


## Ordinary-looking trades today shrink today's insider heat.
static func cover_factor(public_trades: int) -> float:
	return pow(0.85, mini(public_trades, 3))


static func nightly(traded_on_tip: bool, vanya: bool) -> float:
	return (3.0 if traded_on_tip else 7.0) + (2.5 if vanya else 0.0)
