extends GutTest

# Verifies the seeded resolution is deterministic: the same day + same approved-ticker
# count must produce the same P/L, so balance tuning and bug repro are reproducible.
func test_resolution_is_deterministic() -> void:
	GameState.day_number = 3
	GameState.approved_tickers.clear()
	GameState.approved_tickers.append("MICRO")

	var terminal = load("res://src/terminal/Terminal.tscn").instantiate()
	add_child_autofree(terminal)
	await wait_frames(1)  # let _ready / @onready resolve

	terminal.selected_ticker = "MICRO"
	terminal.order_type = "LONG"
	terminal.position_size = 1000.0
	terminal.leverage = 1.0

	var a = terminal._resolve_trade(0.75)
	var b = terminal._resolve_trade(0.75)
	assert_eq(a["pl"], b["pl"], "Same day + ticker count must resolve to identical P/L")
	assert_true(a.has("is_insider") and a["is_insider"], "Insider trades must be flagged")
