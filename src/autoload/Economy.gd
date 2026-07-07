extends Node

const DAILY_RENT:           float = 1200.0
const DAILY_TERMINAL_FEE:   float = 800.0
const MARGIN_INTEREST_RATE: float = 0.015

var margin_borrowed: float = 0.0

func _ready() -> void:
	EventBus.trade_executed.connect(_on_trade_executed)

func reset() -> void:
	margin_borrowed = 0.0

# The invoice contains only the NON-NEGOTIABLE costs (rent, fees, interest).
# Debt repayment is the player's choice — lump or chunks, via the Ledger's
# optional installment action (GDD §6.2) — never a forced line item.
func build_invoice(_day: int) -> Array:
	var items: Array = []
	items.append({"label": "Daily Rent",      "amount": -DAILY_RENT})
	items.append({"label": "Terminal & Data", "amount": -DAILY_TERMINAL_FEE})
	if margin_borrowed > 0.0:
		var interest = margin_borrowed * MARGIN_INTEREST_RATE
		items.append({"label": "Margin Interest", "amount": -interest})
	return items

func settle_invoice(paid_items: Array) -> bool:
	var total: float = 0.0
	for item in paid_items:
		total += item["amount"]
	if GameState.subtract_balance(-total):
		# The day's borrowed margin is repaid with the invoice's interest line.
		margin_borrowed = 0.0
		EventBus.invoice_settled.emit()
		return true
	return false

func _on_trade_executed(result: Dictionary) -> void:
	GameState.add_balance(result.get("pl", 0.0))
	var order = result.get("order_type", "LONG")
	if order in ["MARGIN_LONG", "MARGIN_SHORT"]:
		# Accumulate across the day — it used to be overwritten per trade and zeroed
		# by any later cash trade, so interest was almost never actually charged.
		margin_borrowed += result.get("position", 0.0) * (result.get("leverage", 1.0) - 1.0)
