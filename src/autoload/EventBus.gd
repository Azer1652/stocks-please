extends Node

# Phase signals
signal phase_changed(new_phase: String)
signal day_advanced(day_number: int)
signal focus_spent(amount: int, remaining: int)
signal focus_exhausted()

# Tip / verification signals
signal tip_approved(tip: Resource)
signal tip_shredded(tip: Resource)
signal discrepancy_found(tip: Resource, discrepancy_id: String)
signal magnifier_activated(document: Node)
signal uv_lamp_activated(document: Node)
signal signature_overlay_activated(tip: Resource)
signal tool_used(tool_name: String, cost: int)

# Trade signals
signal trade_executed(result: Dictionary)
signal ticker_unlocked(ticker: String)

# Economy signals
signal balance_changed(new_balance: float)
signal debt_changed(new_debt: float)
signal invoice_generated(line_items: Array)
signal invoice_settled()
signal bribe_skipped(informant_name: String)

# Heat signals
signal heat_changed(new_value: float)
signal heat_band_changed(new_band: String)
signal audit_triggered()
signal raid_triggered()

# Shop signals
signal upgrade_purchased(upgrade_id: String)
