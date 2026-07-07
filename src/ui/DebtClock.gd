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
	# Today still counts: the fail check is day_number > deadline, so on day 1 of a
	# 30-day deadline there are 30 trading days left, not 29.
	var days_left = ACT_1_DEADLINE - GameState.day_number + 1
	days_label.text = "DAYS LEFT: " + str(max(0, days_left))
	modulate = Color(1.0, 0.2, 0.2) if days_left <= 5 else Color(1.0, 1.0, 1.0)
