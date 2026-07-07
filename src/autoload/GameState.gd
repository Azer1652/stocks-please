extends Node

# Economy
var balance: float = 25000.0
var debt: float = 2000000.0
var day_number: int = 1

# Campaign state
var act: int = 1
var path: String = "UNDECIDED"        # "UNDECIDED", "SYNDICATE", "STRAIGHT"
var insider_trades_executed: int = 0   # clean-hands gate

# Relationship meters
var broker_trust: float = 50.0        # 0–100

# Progression
var unlocked_order_types: Array[String] = ["LONG"]
var unlocked_tiers: Array[int] = [1]
var owned_upgrades: Array[String] = []

# Pending board (future-dated tips)
var pending_tips: Array = []
var board_capacity: int = 4

# Day state (reset each day)
var approved_tickers: Array[String] = []
# Per-ticker confidence (0–1), set when a tip is approved based on how thoroughly the
# player verified it (GDD §5.3). Cleared each day with approved_tickers.
var ticker_confidence: Dictionary = {}
# Per-ticker direction from the tip (+1 long / -1 short) — the terminal places the
# order that matches the tip (GDD §5.3 "direction edge").
var ticker_direction: Dictionary = {}

func _ready() -> void:
	EventBus.trade_executed.connect(_on_trade_executed)

# Restores a fresh campaign. Autoloads persist across reload_current_scene(), so this
# must be called explicitly when starting a new run (e.g. from the ending screen).
func reset() -> void:
	balance = 25000.0
	debt = 2000000.0
	day_number = 1
	act = 1
	path = "UNDECIDED"
	insider_trades_executed = 0
	broker_trust = 50.0
	unlocked_order_types = ["LONG"]
	unlocked_tiers = [1]
	owned_upgrades = []
	pending_tips = []
	board_capacity = 4
	approved_tickers = []
	ticker_confidence = {}
	ticker_direction = {}

func add_balance(amount: float) -> void:
	balance += amount
	EventBus.balance_changed.emit(balance)

func subtract_balance(amount: float) -> bool:
	if balance >= amount:
		balance -= amount
		EventBus.balance_changed.emit(balance)
		return true
	return false

func reduce_debt(amount: float) -> void:
	debt = max(0.0, debt - amount)
	EventBus.debt_changed.emit(debt)

func approve_ticker(ticker: String, confidence: float = 0.5, direction: int = 1) -> void:
	if ticker not in approved_tickers:
		approved_tickers.append(ticker)
		ticker_confidence[ticker] = confidence
		ticker_direction[ticker] = direction
		EventBus.ticker_unlocked.emit(ticker)

# An insider edge is single-use: executing the trade burns the unlock (GDD §5.4
# "don't sit on alpha" — and the anti-exploit for re-executing the same tip).
func consume_ticker(ticker: String) -> void:
	approved_tickers.erase(ticker)
	ticker_confidence.erase(ticker)
	ticker_direction.erase(ticker)

func begin_day() -> void:
	approved_tickers.clear()
	ticker_confidence.clear()
	ticker_direction.clear()

func pin_tip(tip: Resource) -> bool:
	if pending_tips.size() >= board_capacity:
		return false
	pending_tips.append(tip)
	return true

func _on_trade_executed(result: Dictionary) -> void:
	if result.get("is_insider", false):
		insider_trades_executed += 1

func is_ending_reachable(ending_id: String) -> bool:
	match ending_id:
		"CLEAN_HANDS":
			return insider_trades_executed == 0
		"KINGPIN":
			return balance >= 50000000.0 and "shell_company" in owned_upgrades
		_:
			return true
