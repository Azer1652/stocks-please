extends Control

@onready var advance_button: Button = $AdvanceButton

func _ready() -> void:
	EventBus.phase_changed.connect(_on_phase_changed)
	advance_button.pressed.connect(_on_advance_pressed)
	visible = false

func _on_phase_changed(phase: String) -> void:
	visible = (phase == DayManager.PHASE_PHONE)

func _on_advance_pressed() -> void:
	SaveManager.save()
	DayManager.advance_day()
