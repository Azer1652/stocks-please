extends Node2D

@onready var drag_controller = $DragControllerNode
@onready var documents_parent: Node2D = $Documents
@onready var focus_label: Label = $HUD/FocusLabel
@onready var go_to_market_button: Button = $HUD/GoToMarketButton

func _ready() -> void:
	for doc in documents_parent.get_children():
		drag_controller.register_document(doc)
	EventBus.focus_spent.connect(_on_focus_spent)
	EventBus.phase_changed.connect(_on_phase_changed)
	go_to_market_button.pressed.connect(func(): DayManager.enter_phase(DayManager.PHASE_TERMINAL))
	_refresh_focus_label()

func _on_focus_spent(_amount: int, remaining: int) -> void:
	focus_label.text = "FOCUS: " + str(remaining)

func _refresh_focus_label() -> void:
	focus_label.text = "FOCUS: " + str(DayManager.focus_remaining)

func _on_phase_changed(phase: String) -> void:
	visible = (phase == DayManager.PHASE_INBOX)
