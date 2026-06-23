extends Area2D

func _ready() -> void:
	add_to_group("drop_target")

func document_dropped(doc: Node) -> void:
	if not doc.tip_data:
		return
	if not DayManager.spend_focus(1):
		return
	var verdict = Validator.check(doc.tip_data, "APPROVE", GameState.day_number)
	match verdict.outcome:
		"LEGIT_APPROVED":
			var confidence: float = doc.verification_confidence() if doc.has_method("verification_confidence") else 0.5
			GameState.approve_ticker(doc.tip_data.company.ticker, confidence)
			EventBus.tip_approved.emit(doc.tip_data)
		"STING_APPROVED":
			HeatSystem.add_heat("sting_triggered")
			EventBus.tip_approved.emit(doc.tip_data)
		"FORGERY_APPROVED":
			EventBus.tip_approved.emit(doc.tip_data)
		"LEGIT_SHREDDED":
			GameState.broker_trust -= 5.0
	doc.queue_free()
