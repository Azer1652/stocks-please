extends Node

# Public-market simulation (GDD §5.6): price-history series + the no-edge resolution
# the honest path trades against, plus the Pattern Day Trader throttle (GDD §22).

var _rng := RandomNumberGenerator.new()
var _price_series: Dictionary = {}

# The public watchlist — always tradeable, independent of insider tiers (GDD §9).
const WATCHLIST: Array[String] = ["ACME", "NORDR", "HELIX", "TZER"]

# Pattern Day Trader rule: while the account is under this balance, day trades are
# limited within a rolling window (GDD §5.6 / §22).
const PDT_BALANCE_FLOOR: float = 25000.0
const PDT_MAX_TRADES: int = 3        # per rolling window
const PDT_WINDOW_DAYS: int = 5

# Each entry: the day a public day-trade was placed. Trimmed to the rolling window.
var _public_trade_days: Array[int] = []

# A small fee/spread drag so careless public trading slowly bleeds (GDD §5.6).
const PUBLIC_FEE_RATE: float = 0.01

# Small, capped edge for reading the tape (GDD §5.6: "the only edge comes from the
# player reading the chart and public info well, and it's capped low"). The underlying
# move tilts toward the visible chart trend, so trading WITH the trend has slightly
# positive EV before fees — and against it, slightly negative.
const TREND_BIAS: float = 0.012

func _ready() -> void:
	# Default seed; DayManager reseeds for a fresh campaign.
	_rng.seed = 1

func initialize(new_seed: int) -> void:
	_rng.seed = new_seed
	_price_series.clear()
	_public_trade_days.clear()

func reset() -> void:
	_price_series.clear()
	_public_trade_days.clear()

func get_prices(ticker: String, count: int = 30) -> Array[float]:
	if ticker not in _price_series:
		_generate_series(ticker, count)
	var series: Array[float] = _price_series[ticker]
	return series

func _generate_series(ticker: String, count: int) -> void:
	var series: Array[float] = []
	# Seed per ticker so a given ticker's chart is stable within a run.
	var local := RandomNumberGenerator.new()
	local.seed = _rng.seed + hash(ticker)
	var price = local.randf_range(10.0, 200.0)
	for i in count:
		price += local.randf_range(-price * 0.03, price * 0.03)
		series.append(max(0.01, price))
	_price_series[ticker] = series

# A short headline so the honest path has *some* public info to read (GDD §5.6).
func public_info(ticker: String) -> String:
	var series := get_prices(ticker)
	if series.size() < 2:
		return "No recent coverage."
	var trend := series[-1] - series[0]
	if trend > 0.0:
		return "%s: analysts note steady upward momentum this month." % ticker
	return "%s: shares slid this month amid soft volume." % ticker

# --- Pattern Day Trader throttle -------------------------------------------------

func _trim_window(today: int) -> void:
	_public_trade_days = _public_trade_days.filter(
		func(d): return d > today - PDT_WINDOW_DAYS
	)

# True if the player is allowed to place another public day-trade today.
func can_day_trade(balance: float, today: int) -> bool:
	if balance >= PDT_BALANCE_FLOOR:
		return true
	_trim_window(today)
	return _public_trade_days.size() < PDT_MAX_TRADES

func day_trades_remaining(balance: float, today: int) -> int:
	if balance >= PDT_BALANCE_FLOOR:
		return -1   # -1 = unlimited
	_trim_window(today)
	return max(0, PDT_MAX_TRADES - _public_trade_days.size())

# Resolve a public trade through the NO-EDGE branch (GDD §5.6): direction edge ≈ 0,
# minus a fee/spread drag, full market variance, ~0 Heat.
func resolve_public_trade(order: Dictionary) -> Dictionary:
	var today: int = order.get("day", 1)
	if order.get("is_day_trade", true):
		_public_trade_days.append(today)
	var size: float = order.get("position_size", 0.0)
	var direction: float = 1.0 if order.get("order_type", "LONG") == "LONG" else -1.0
	# Underlying move the player bet on: real market variance, tilted slightly toward
	# the chart trend so chart-reading is worth something (see TREND_BIAS).
	var move := _rng.randf_range(-0.06, 0.06)
	var ticker: String = order.get("ticker", "")
	if ticker != "":
		var series := get_prices(ticker)
		move += TREND_BIAS * signf(series[-1] - series[0])
	var gross := size * direction * move
	var fee := size * PUBLIC_FEE_RATE
	return {
		"pl": gross - fee,
		"is_insider": false,
		"order_type": order.get("order_type", "LONG"),
		"position": size,
		"leverage": 1.0,
	}
