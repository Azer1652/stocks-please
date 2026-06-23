extends Node

@onready var desk_scene:     Node    = $DeskScene
@onready var terminal_scene: Node    = $TerminalScene
@onready var ledger_scene:   Node    = $LedgerScene
@onready var phone_scene:    Node    = $PhoneScene
@onready var ending_screen:  Control = $EndingScreen

func _ready() -> void:
	EventBus.phase_changed.connect(_on_phase_changed)
	DayManager.start_day()

func _on_phase_changed(phase: String) -> void:
	desk_scene.visible     = false
	terminal_scene.visible = false
	ledger_scene.visible   = false
	phone_scene.visible    = false
	ending_screen.visible  = false

	match phase:
		DayManager.PHASE_INBOX:
			desk_scene.visible = true
		DayManager.PHASE_TERMINAL:
			terminal_scene.visible = true
		DayManager.PHASE_LEDGER:
			ledger_scene.visible = true
		DayManager.PHASE_PHONE:
			phone_scene.visible = true
		_:
			if phase.begins_with("ENDING"):
				ending_screen.visible = true
				ending_screen.show_ending(phase)
