extends GutTest

func before_each() -> void:
	HeatSystem.reset()

func test_audit_fires_when_crossing_into_critical() -> void:
	HeatSystem.heat = 70.0
	HeatSystem._previous_band = "HIGH"
	watch_signals(EventBus)
	HeatSystem.add_heat("sting_triggered")  # +30 -> 100 (>=75 from a non-critical band)
	assert_signal_emitted(EventBus, "audit_triggered", "Audit must fire when heat first crosses 75")

func test_audit_does_not_refire_when_already_critical() -> void:
	HeatSystem.heat = 80.0
	HeatSystem._previous_band = "CRITICAL"
	watch_signals(EventBus)
	HeatSystem.add_heat("win_streak")  # small bump, still critical
	assert_signal_not_emitted(EventBus, "audit_triggered", "Audit must not refire while already critical")

func test_band_reports_correctly() -> void:
	HeatSystem.heat = 60.0
	assert_eq(HeatSystem.band(), "HIGH")
	HeatSystem.heat = 0.0
	assert_eq(HeatSystem.band(), "LOW")

func test_order_type_maps_to_heat_source() -> void:
	assert_eq(HeatSystem.ORDER_HEAT.get("MARGIN_LONG"), "trade_margin",
		"Margin orders must map to the trade_margin heat source")
