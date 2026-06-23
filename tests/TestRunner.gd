extends Node

# Dependency-free test runner for the pure-logic systems. No third-party addon, so it
# never breaks when Godot updates. Run it headless:
#   godot --headless res://tests/TestRunner.tscn
# Exit code = number of failed checks (0 = all good). You can also just press F6 on this
# scene inside the editor and read the Output panel.

var _checks := 0
var _failures := 0

func _ready() -> void:
	print("== STOCKS, PLEASE — test run ==")
	_test_economy()
	_test_heat()
	await _test_trade_determinism()
	print("\nResult: %d checks, %d failure(s)" % [_checks, _failures])
	get_tree().quit(_failures)

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  ", label)
	else:
		_failures += 1
		printerr("  FAIL  ", label)

func _test_economy() -> void:
	print("\n[Economy]")
	GameState.reset()
	Economy.reset()

	var labels: Array = []
	for item in Economy.build_invoice(1):
		labels.append(item["label"])
	_check("Daily Rent" in labels, "invoice includes Daily Rent")
	_check("Terminal & Data" in labels, "invoice includes Terminal & Data")

	GameState.balance = 100.0
	var ok = GameState.subtract_balance(200.0)
	_check(ok == false, "subtract_balance refuses when funds are insufficient")
	_check(GameState.balance == 100.0, "balance is unchanged after a failed subtract")

func _test_heat() -> void:
	print("\n[HeatSystem]")
	HeatSystem.reset()
	HeatSystem.heat = 90.0
	HeatSystem.add_heat("sting_triggered")  # +30 should clamp at 100
	_check(HeatSystem.heat == 100.0, "heat clamps at 100")

	# Audit must fire the first time heat crosses into the CRITICAL band (75-90).
	HeatSystem.reset()
	HeatSystem.heat = 70.0
	HeatSystem._previous_band = "HIGH"
	var fired := [false]
	var cb := func(): fired[0] = true
	EventBus.audit_triggered.connect(cb)
	HeatSystem.add_heat("perfect_timing")  # +8 -> 78 (CRITICAL, not yet a raid)
	EventBus.audit_triggered.disconnect(cb)
	_check(fired[0], "audit_triggered fires when first crossing 75")

	_check(HeatSystem.ORDER_HEAT.get("MARGIN_LONG") == "trade_margin",
		"MARGIN_LONG maps to the trade_margin heat source")

func _test_trade_determinism() -> void:
	print("\n[Trade]")
	GameState.reset()
	GameState.day_number = 3
	GameState.approved_tickers.clear()
	GameState.approved_tickers.append("MICRO")

	var terminal = load("res://src/terminal/Terminal.tscn").instantiate()
	add_child(terminal)
	await get_tree().process_frame  # let @onready/_ready resolve

	terminal.selected_ticker = "MICRO"
	terminal.order_type = "LONG"
	terminal.position_size = 1000.0
	terminal.leverage = 1.0

	var a = terminal._resolve_trade(0.75)
	var b = terminal._resolve_trade(0.75)
	_check(a["pl"] == b["pl"], "seeded resolution is deterministic for the same day/ticker count")
	_check(a.get("is_insider", false), "insider trades are flagged is_insider")

	terminal.queue_free()
