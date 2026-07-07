# Must be a CanvasItem (Control), not a plain Node: CanvasItem visibility only
# propagates through CanvasItem parents, so as a Node the chart line / result label /
# flash ignored Terminal.visible and drew on top of the desk in every phase.
extends Control

@onready var chart_line: Line2D      = $ChartLine
@onready var result_label: Label     = $ResultLabel
@onready var screen_flash: ColorRect = $ScreenFlash

func play(result: Dictionary) -> void:
	result_label.visible = false
	_thrash_chart()
	await get_tree().create_timer(0.3).timeout
	await _ratchet()
	_reveal(result)

func _thrash_chart() -> void:
	var base_y := chart_line.position.y
	var t = create_tween().set_loops(6)
	t.tween_property(chart_line, "position:y", base_y - 20.0, 0.05)
	t.tween_property(chart_line, "position:y", base_y + 20.0, 0.05)
	t.finished.connect(func(): chart_line.position.y = base_y)

func _ratchet() -> void:
	for d in [0.05, 0.05, 0.07, 0.10, 0.14, 0.18, 0.22, 0.28]:
		AudioManager.play("ratchet_click")
		await get_tree().create_timer(d).timeout

func _reveal(result: Dictionary) -> void:
	var pl: float = result.get("pl", 0.0)
	var win: bool = pl > 0.0

	result_label.text     = ("+" if win else "") + "$" + str(snapped(pl, 0.01))
	result_label.modulate = Color(0.2, 1.0, 0.2) if win else Color(1.0, 0.2, 0.2)
	result_label.visible  = true

	screen_flash.color   = Color(0.0, 1.0, 0.0, 0.4) if win else Color(1.0, 0.0, 0.0, 0.4)
	screen_flash.visible = true
	var tween = create_tween()
	tween.tween_property(screen_flash, "color:a", 0.0, 0.5)
	tween.finished.connect(func(): screen_flash.visible = false)

	AudioManager.play("win_chime" if win else "loss_siren")
