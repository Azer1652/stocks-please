extends Node

var heat: float = 0.0
const MAX_HEAT: float = 100.0

const HEAT_SOURCES: Dictionary = {
	"trade_long":         2.0,
	"trade_short":        4.0,
	"trade_margin":       6.0,
	"trade_options":      10.0,
	"perfect_timing":     8.0,
	"outsized_leverage":  8.0,
	"bribe_skipped":      5.0,
	"sting_triggered":    30.0,
	"sting_dodged":       -5.0,
	"win_streak":         3.0,
	"decoy_trade":       -15.0,
	"day_passive_decay":  -5.0,
}

# Canonical order-type strings → their heat source. Keep these strings in sync with
# TradeScreen (emitter) and Economy (consumer). Concatenating "trade_"+type silently
# missed MARGIN_LONG/SHORT, so map explicitly.
const ORDER_HEAT: Dictionary = {
	"LONG":         "trade_long",
	"SHORT":        "trade_short",
	"MARGIN_LONG":  "trade_margin",
	"MARGIN_SHORT": "trade_margin",
	"OPTIONS":      "trade_options",
}

const BANDS: Array = [
	{"name": "LOW",      "min": 0.0,  "max": 25.0},
	{"name": "ELEVATED", "min": 25.0, "max": 50.0},
	{"name": "HIGH",     "min": 50.0, "max": 75.0},
	{"name": "CRITICAL", "min": 75.0, "max": 90.0},
	{"name": "MAXIMUM",  "min": 90.0, "max": 100.0},
]

var _previous_band: String = "LOW"

func _ready() -> void:
	EventBus.bribe_skipped.connect(func(_n): add_heat("bribe_skipped"))
	EventBus.trade_executed.connect(_on_trade_executed)

func reset() -> void:
	heat = 0.0
	_previous_band = "LOW"

func add_heat(source: String, override_amount: float = NAN) -> void:
	var amount = override_amount if not is_nan(override_amount) else HEAT_SOURCES.get(source, 0.0)
	# Capture the band BEFORE the heat change so the audit edge can be detected.
	var prior_band := _previous_band
	heat = clamp(heat + amount, 0.0, MAX_HEAT)
	EventBus.heat_changed.emit(heat)
	_check_band_change()
	if heat >= MAX_HEAT:
		EventBus.raid_triggered.emit()
	elif heat >= 75.0 and prior_band not in ["CRITICAL", "MAXIMUM"]:
		EventBus.audit_triggered.emit()

func decay() -> void:
	add_heat("day_passive_decay")

func band() -> String:
	for b in BANDS:
		if heat >= b["min"] and heat < b["max"]:
			return b["name"]
	return "MAXIMUM"

func _check_band_change() -> void:
	var current = band()
	if current != _previous_band:
		_previous_band = current
		EventBus.heat_band_changed.emit(current)

func _on_trade_executed(result: Dictionary) -> void:
	# Public-market (honest-path) trades run cold: a retail investor reading public
	# charts looks like nothing suspicious (GDD §5.6 / §7.2 note).
	if not result.get("is_insider", false):
		return
	var src = ORDER_HEAT.get(result.get("order_type", "LONG"), "trade_long")
	add_heat(src)
	# "Statistically improbable conviction" (GDD §7.2): heavy leverage is a tell the
	# player controls — unlike the old hardcoded perfect_timing flag on every trade,
	# which guaranteed a raid after exactly 10 trades no matter how they played.
	if result.get("leverage", 1.0) >= 3.0:
		add_heat("outsized_leverage")
	if result.get("perfect_timing", false):
		add_heat("perfect_timing")
