extends Control

# Set false before shipping — heat is visible during development only.
const DEBUG_VISIBLE := true

@onready var mercury_bar: ColorRect = $MercuryBar
@onready var band_label: Label      = $BandLabel

const BAR_MAX_HEIGHT: float = 200.0

func _ready() -> void:
	visible = DEBUG_VISIBLE
	EventBus.heat_changed.connect(_on_heat_changed)
	EventBus.heat_band_changed.connect(_on_band_changed)

func _on_heat_changed(value: float) -> void:
	var t = value / HeatSystem.MAX_HEAT
	mercury_bar.size.y = BAR_MAX_HEIGHT * t
	mercury_bar.color  = Color(t, 1.0 - t, 0.0)

func _on_band_changed(band: String) -> void:
	band_label.text = band
	if band == "MAXIMUM":
		var tween = create_tween().set_loops(5)
		tween.tween_property(self, "modulate:a", 0.3, 0.1)
		tween.tween_property(self, "modulate:a", 1.0, 0.1)
