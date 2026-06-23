extends GutTest

func test_invoice_has_rent() -> void:
	GameState.debt = 2000000.0
	GameState.balance = 25000.0
	Economy.margin_borrowed = 0.0
	var items = Economy.build_invoice(1)
	var labels = items.map(func(i): return i["label"])
	assert_has(labels, "Daily Rent", "Invoice must contain rent")
	assert_has(labels, "Terminal & Data", "Invoice must contain terminal fee")

func test_balance_unchanged_on_insufficient_subtract() -> void:
	GameState.balance = 100.0
	var result = GameState.subtract_balance(200.0)
	assert_false(result, "subtract_balance should return false when insufficient")
	assert_eq(GameState.balance, 100.0, "Balance must be unchanged on failed subtraction")

func test_heat_clamps_at_max() -> void:
	HeatSystem.heat = 90.0
	HeatSystem.add_heat("sting_triggered")  # adds 30 — should clamp at 100
	assert_eq(HeatSystem.heat, 100.0, "Heat must not exceed 100")
