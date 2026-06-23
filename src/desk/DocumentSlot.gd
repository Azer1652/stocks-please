extends Area2D

func _ready() -> void:
	add_to_group("drop_target")

func document_dropped(doc: Node) -> void:
	if not doc.tip_data:
		return
	if not DayManager.spend_focus(1):
		return
	var verdict = Validator.check(doc.tip_data, "APPROVE")
	match verdict.outcome:
		"LEGIT_APPROVED":
			GameState.approve_ticker(doc.tip_data.company.ticker)
			EventBus.tip_approved.emit(doc.tip_data)
		"STING_APPROVED":
			HeatSystem.add_heat("sting_triggered")
			EventBus.tip_approved.emit(doc.tip_data)
		"FORGERY_APPROVED":
			EventBus.tip_approved.emit(doc.tip_data)
		"LEGIT_SHREDDED":
			GameState.broker_trust -= 5.0
	doc.queue_free()
