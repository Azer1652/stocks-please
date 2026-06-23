extends VBoxContainer

signal leverage_changed(value: float)

@onready var slider: HSlider  = $HSlider
@onready var lbl: Label       = $SliderLabel
@onready var warn: Label      = $WarningLabel

func _ready() -> void:
	slider.value_changed.connect(_on_change)

func _on_change(v: float) -> void:
	lbl.text = "LEVERAGE: " + str(v) + "x"
	if v >= 3.0:
		warn.text = "MAXIMUM RISK"
		warn.modulate = Color(1.0, 0.2, 0.2)
	elif v >= 2.0:
		warn.text = "MARGIN TERRITORY"
		warn.modulate = Color(1.0, 0.85, 0.0)
	else:
		warn.text = ""
	leverage_changed.emit(v)
