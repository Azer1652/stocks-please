extends Node

# This is a signal bus: it ONLY declares signals. They are emitted and connected from
# other scripts, so GDScript's "unused_signal" check (which only looks inside this file)
# flags every one. The @warning_ignore lines below silence that — the signals are used.

# Phase signals
@warning_ignore("unused_signal")
signal phase_changed(new_phase: String)
@warning_ignore("unused_signal")
signal day_advanced(day_number: int)
@warning_ignore("unused_signal")
signal focus_spent(amount: int, remaining: int)
@warning_ignore("unused_signal")
signal focus_exhausted()

# Tip / verification signals
@warning_ignore("unused_signal")
signal tip_approved(tip: Resource)
@warning_ignore("unused_signal")
signal tip_shredded(tip: Resource)
@warning_ignore("unused_signal")
signal discrepancy_found(tip: Resource, discrepancy_id: String)
@warning_ignore("unused_signal")
signal magnifier_activated(document: Node)
@warning_ignore("unused_signal")
signal uv_lamp_activated(document: Node)
@warning_ignore("unused_signal")
signal signature_overlay_activated(tip: Resource)
@warning_ignore("unused_signal")
signal tool_used(tool_name: String, cost: int)

# Trade signals
@warning_ignore("unused_signal")
signal trade_executed(result: Dictionary)
@warning_ignore("unused_signal")
signal ticker_unlocked(ticker: String)

# Economy signals
@warning_ignore("unused_signal")
signal balance_changed(new_balance: float)
@warning_ignore("unused_signal")
signal debt_changed(new_debt: float)
@warning_ignore("unused_signal")
signal invoice_generated(line_items: Array)
@warning_ignore("unused_signal")
signal invoice_settled()
@warning_ignore("unused_signal")
signal bribe_skipped(informant_name: String)

# Heat signals
@warning_ignore("unused_signal")
signal heat_changed(new_value: float)
@warning_ignore("unused_signal")
signal heat_band_changed(new_band: String)
@warning_ignore("unused_signal")
signal audit_triggered()
@warning_ignore("unused_signal")
signal raid_triggered()

# Shop signals
@warning_ignore("unused_signal")
signal upgrade_purchased(upgrade_id: String)
