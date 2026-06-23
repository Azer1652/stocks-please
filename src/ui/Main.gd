extends Node

@onready var desk_scene:     CanvasItem = $DeskScene
@onready var terminal_scene: CanvasItem = $TerminalScene
@onready var ledger_scene:   CanvasItem = $LedgerScene
@onready var phone_scene:    CanvasItem = $PhoneScene
@onready var ending_screen:  Control    = $EndingScreen
@onready var hud:            CanvasLayer = $HUD

func _ready() -> void:
	EventBus.phase_changed.connect(_on_phase_changed)
	# Seed the public market deterministically (GODOT_PLAN §12 seeded determinism).
	MarketSim.initialize(20260623)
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
				hud.visible = false
				ending_screen.show_ending(phase)
