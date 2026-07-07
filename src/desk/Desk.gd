extends Node2D

const DOCUMENT_SCENE := preload("res://src/desk/Document.tscn")
# age_days = how many days before "today" the fax claims it was issued. Dates are
# rebased to the current day on spawn — with absolute dates every tip went stale on
# day 4 and the insider path died for the rest of the campaign. The tip_stale entry
# is issued 4 days back on purpose so the FRESH_2D rule stays exercised (from day 5).
const TIP_POOL: Array[Dictionary] = [
	{"path": "res://data/tips/tip_clean.tres", "age_days": 0},
	{"path": "res://data/tips/tip_spoof.tres", "age_days": 0},
	{"path": "res://data/tips/tip_sting.tres", "age_days": 0},
	{"path": "res://data/tips/tip_stale.tres", "age_days": 4},
]
const SPAWN_POSITIONS: Array[Vector2] = [
	Vector2(620, 520),
	Vector2(940, 540),
	Vector2(1260, 520),
	Vector2(1380, 760),
]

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

	for i in TIP_POOL.size():
		var entry: Dictionary = TIP_POOL[i]
		# duplicate() so rebasing the dates never mutates the cached .tres resource.
		var tip: Resource = load(entry["path"]).duplicate()
		tip.issued_day = max(1, GameState.day_number - int(entry["age_days"]))
		tip.maturity_day = GameState.day_number
		var doc := DOCUMENT_SCENE.instantiate()
		doc.tip_data = tip
		doc.position = SPAWN_POSITIONS[i]
		documents_parent.add_child(doc)

func _on_focus_spent(_amount: int, remaining: int) -> void:
	focus_label.text = _hud_text(remaining)

func _refresh_focus_label() -> void:
	focus_label.text = _hud_text(DayManager.focus_remaining)

# The current day must be visible at the desk or dated faxes can't be judged stale.
func _hud_text(focus: int) -> String:
	return "DAY %d — FOCUS: %d" % [GameState.day_number, focus]
