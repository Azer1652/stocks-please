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
	_test_validator()
	_test_public_market()
	_test_confidence()
	_test_fix_regressions()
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

func _test_validator() -> void:
	print("\n[Validator]")
	var spoof = load("res://data/tips/tip_spoof.tres")
	_check(Validator.TICKER_SPOOF in Validator.detect(spoof, 1),
		"ticker spoof is detected from data (display_ticker != registry)")

	var clean = load("res://data/tips/tip_clean.tres")
	_check(Validator.detect(clean, 1).is_empty(),
		"a clean, fresh tip has no detected discrepancies")
	_check(Validator.check(clean, "APPROVE", 1).outcome == "LEGIT_APPROVED",
		"approving a clean tip is correct")

	# The same clean tip becomes STALE once the freshness window passes.
	_check(Validator.STALE_DATE in Validator.detect(clean, 10),
		"a tip past the freshness window is flagged stale")
	_check(Validator.check(clean, "SHRED", 10).correct,
		"shredding a now-stale tip is correct")

	var sting = load("res://data/tips/tip_sting.tres")
	_check(Validator.check(sting, "APPROVE", 1).outcome == "STING_APPROVED",
		"approving a sting yields STING_APPROVED")

func _test_public_market() -> void:
	print("\n[PublicMarket]")
	GameState.reset()
	HeatSystem.reset()
	MarketSim.initialize(1)

	var before := HeatSystem.heat
	var result := MarketSim.resolve_public_trade({
		"order_type": "LONG", "position_size": 1000.0, "day": 1, "is_day_trade": true,
	})
	_check(result.get("is_insider", true) == false, "public trades are flagged not-insider")
	EventBus.trade_executed.emit(result)
	_check(HeatSystem.heat == before, "public trades generate no heat (the honest path is cold)")

	# PDT throttle: under $25k, only 3 day-trades per window.
	MarketSim.reset()
	GameState.balance = 1000.0
	_check(MarketSim.can_day_trade(1000.0, 1), "first public day-trade is allowed under $25k")
	for i in 3:
		MarketSim.resolve_public_trade({
			"order_type": "LONG", "position_size": 100.0, "day": 1, "is_day_trade": true,
		})
	_check(not MarketSim.can_day_trade(1000.0, 1), "PDT blocks the 4th day-trade in the window")
	_check(MarketSim.can_day_trade(1000.0, 99), "the window clears after PDT_WINDOW_DAYS")

func _test_confidence() -> void:
	print("\n[Confidence]")
	GameState.reset()
	GameState.approve_ticker("MICRO", 0.9)
	_check(GameState.ticker_confidence.get("MICRO", 0.0) == 0.9,
		"approving a ticker stores its verification confidence")
	GameState.begin_day()
	_check(GameState.ticker_confidence.is_empty(),
		"per-ticker confidence resets at the start of a day")

# Regression coverage for the FINDINGS.md fixes.
func _test_fix_regressions() -> void:
	print("\n[FixRegressions]")

	# G1/G2: an insider unlock is single-use and stores the tip's direction.
	GameState.reset()
	GameState.approve_ticker("MICRO", 0.9, -1)
	_check(GameState.ticker_direction.get("MICRO") == -1,
		"approve_ticker stores the tip's direction")
	GameState.consume_ticker("MICRO")
	_check(GameState.approved_tickers.is_empty(), "consume_ticker burns the unlock")
	_check(GameState.ticker_confidence.is_empty(), "consume_ticker clears confidence")
	_check(GameState.ticker_direction.is_empty(), "consume_ticker clears direction")

	# I4: an unsigned memo (no executive) is a detectable forgery — the sting's tell.
	var sting = load("res://data/tips/tip_sting.tres")
	_check(Validator.SIGNATURE_MISMATCH in Validator.detect(sting, 1),
		"a tip without an executive signature is detectable (UV_SIGNATURE)")

	# G3: dodging a sting bleeds heat via the sting_dodged source.
	HeatSystem.reset()
	HeatSystem.heat = 20.0
	HeatSystem.add_heat("sting_dodged")
	_check(HeatSystem.heat == 15.0, "shredding a sting cools heat (sting_dodged)")

	# G7: margin accumulates across the day and is repaid at settlement.
	GameState.reset()
	Economy.reset()
	EventBus.trade_executed.emit({"pl": 0.0, "order_type": "MARGIN_LONG",
		"position": 1000.0, "leverage": 3.0, "is_insider": false})
	EventBus.trade_executed.emit({"pl": 0.0, "order_type": "MARGIN_SHORT",
		"position": 1000.0, "leverage": 2.0, "is_insider": false})
	_check(Economy.margin_borrowed == 3000.0, "margin borrowing accumulates across trades")
	_check(Economy.settle_invoice(Economy.build_invoice(1)), "invoice with interest settles")
	_check(Economy.margin_borrowed == 0.0, "settlement repays the borrowed margin")

	# G8: the invoice no longer carries a forced debt installment.
	GameState.reset()
	Economy.reset()
	for item in Economy.build_invoice(1):
		_check(not item.get("is_debt", false), "invoice item '%s' is not a debt installment" % item["label"])

	# M5: public trades tilt toward the visible chart trend (with-trend beats fee).
	MarketSim.initialize(42)
	var series: Array[float] = MarketSim.get_prices("ACME")
	var trend_up: bool = series[-1] - series[0] > 0.0
	var total := 0.0
	for i in 200:
		var r = MarketSim.resolve_public_trade({"ticker": "ACME",
			"order_type": "LONG" if trend_up else "SHORT",
			"position_size": 1000.0, "day": 1, "is_day_trade": false})
		total += r["pl"]
	# Without the trend bias the expected total is exactly -2000 (pure fee drag);
	# with it, about +400. -1000 separates the two by ~2 sigma each way.
	_check(total > -1000.0, "trading with the trend roughly offsets the fee drag over 200 trades")
