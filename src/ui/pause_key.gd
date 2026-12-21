class_name PauseKey
extends View
## Touch only: what Esc does on a keyboard.

signal wanted

const AT := {"morning": Rect2(588, 70, 44, 28), "ledger": Rect2(584, 70, 48, 28), "night": Rect2(604, 4, 32, 28), "terminal": Rect2(478, 3, 40, 16)}
var phase := ""


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func paint() -> void:
	if not Opts.touch or not AT.has(phase): return
	var r: Rect2 = AT[phase]
	var hot := zone("pause", r)
	draw_rect(r, Color(0, 0, 0, 0.8 if hot else 0.45))
	Px.frame(self, r, Color("b9c4d8", 0.7))
	var c := r.get_center().floor()
	var h := minf(12.0, r.size.y - 6)
	for x: float in [-5.0, 2.0]: draw_rect(Rect2(c.x + x, c.y - h / 2, 3, h), Color("e6dfcc"))


func pressed(id: String) -> void:
	if id != "": get_viewport().set_input_as_handled()


func clicked(_id: String) -> void:
	get_viewport().set_input_as_handled()
	wanted.emit()
