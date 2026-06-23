extends Control

const ACT_1_DEADLINE: int = 30

@onready var owed_label: Label = $OwedLabel
@onready var days_label: Label = $DaysLabel

func _ready() -> void:
	EventBus.debt_changed.connect(func(_v): _refresh())
	EventBus.day_advanced.connect(func(_n): _refresh())
	_refresh()

func _refresh() -> void:
	owed_label.text = "OWED: $" + str(snapped(GameState.debt, 1.0))
	var days_left = ACT_1_DEADLINE - GameState.day_number
	days_label.text = "DAYS LEFT: " + str(max(0, days_left))
	modulate = Color(1.0, 0.2, 0.2) if days_left <= 5 else Color(1.0, 1.0, 1.0)
