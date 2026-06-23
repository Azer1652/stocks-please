extends Area2D

func _ready() -> void:
	add_to_group("drop_target")

func document_dropped(doc: Node) -> void:
	AudioManager.play("shredder")
	if doc.tip_data:
		EventBus.tip_shredded.emit(doc.tip_data)
	doc.queue_free()
