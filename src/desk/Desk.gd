extends Node2D

const DOCUMENT_SCENE := preload("res://src/desk/Document.tscn")
const TIP_POOL: Array[String] = [
	"res://data/tips/tip_clean.tres",
	"res://data/tips/tip_spoof.tres",
	"res://data/tips/tip_sting.tres",
]
const SPAWN_POSITIONS: Array[Vector2] = [
	Vector2(560, 520),
	Vector2(900, 540),
	Vector2(1240, 520),
]

@onready var drag_controller = $DragControllerNode
@onready var documents_parent: Node2D = $Documents
@onready var focus_label: Label = $HUD/FocusLabel
@onready var go_to_market_button: Button = $HUD/GoToMarketButton

func _ready() -> void:
	EventBus.focus_spent.connect(_on_focus_spent)
	EventBus.phase_changed.connect(_on_phase_changed)
	go_to_market_button.pressed.connect(func(): DayManager.enter_phase(DayManager.PHASE_TERMINAL))

func _on_phase_changed(phase: String) -> void:
	visible = (phase == DayManager.PHASE_INBOX)
	if phase == DayManager.PHASE_INBOX:
		_spawn_documents()
		_refresh_focus_label()

func _spawn_documents() -> void:
	for child in documents_parent.get_children():
		child.queue_free()
	drag_controller.all_documents.clear()

	for i in TIP_POOL.size():
		var tip: Resource = load(TIP_POOL[i])
		var doc := DOCUMENT_SCENE.instantiate()
		doc.tip_data = tip
		doc.position = SPAWN_POSITIONS[i]
		documents_parent.add_child(doc)
		drag_controller.register_document(doc)

func _on_focus_spent(_amount: int, remaining: int) -> void:
	focus_label.text = "FOCUS: " + str(remaining)

func _refresh_focus_label() -> void:
	focus_label.text = "FOCUS: " + str(DayManager.focus_remaining)
