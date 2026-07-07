extends Area2D

const TRUST_PENALTY_LEGIT_SHREDDED: float = 5.0

func _ready() -> void:
	add_to_group("drop_target")

# The shred half of the GDD §4.6 outcome matrix: shredding a forgery is free,
# shredding a sting cools you off slightly (you dodged the trap), shredding a
# legit tip costs Broker Trust (the Broker punishes timidity).
func document_dropped(doc: Node) -> void:
	AudioManager.play("shredder")
	if doc.tip_data:
		var verdict = Validator.check(doc.tip_data, "SHRED", GameState.day_number)
		if verdict.outcome == "LEGIT_SHREDDED":
			GameState.broker_trust -= TRUST_PENALTY_LEGIT_SHREDDED
		elif doc.tip_data.is_sting:
			HeatSystem.add_heat("sting_dodged")
		EventBus.tip_shredded.emit(doc.tip_data)
	doc.queue_free()
