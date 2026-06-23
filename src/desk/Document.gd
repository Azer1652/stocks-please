extends Area2D

@export var tip_data: Resource = null

var _is_held: bool = false
var _grab_offset: Vector2 = Vector2.ZERO

const Z_RESTING = 0
const Z_HELD    = 100

enum Face { NORMAL, UV_REVEALED }
var _current_face: Face = Face.NORMAL

# Tracks which tools have already been paid for on this document.
var _examined_tools: Dictionary = {}

@onready var highlight: ColorRect    = $HighlightRect
@onready var face_normal: CanvasItem = $FaceNormal
@onready var face_uv: CanvasItem     = $FaceUV
@onready var ticker_label: Label     = $TickerLabel
@onready var event_label: Label      = $EventLabel
@onready var uv_info_label: Label    = $UVInfoLabel

func _ready() -> void:
	add_to_group("document")
	mouse_entered.connect(func(): if not _is_held: highlight.visible = true)
	mouse_exited.connect(func(): highlight.visible = false)
	if tip_data:
		_populate_from_tip()

func _populate_from_tip() -> void:
	var ticker: String = tip_data.display_ticker if tip_data.display_ticker != "" else tip_data.company.ticker
	ticker_label.text = "TIP FAX — " + ticker
	event_label.text  = tip_data.event_text

	if tip_data.executive:
		uv_info_label.text = "SIGNED: %s\n%s\nUID: %04d" % [
			tip_data.executive.exec_name,
			tip_data.executive.title,
			tip_data.issued_day
		]
	else:
		uv_info_label.text = "NO SIGNATURE\nUID: %04d" % tip_data.issued_day

func _input_event(_viewport, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_drag()
		else:
			_end_drag()

func _process(_delta: float) -> void:
	if _is_held:
		global_position = get_global_mouse_position() + _grab_offset

func _begin_drag() -> void:
	_is_held = true
	_grab_offset = global_position - get_global_mouse_position()
	z_index = Z_HELD
	get_tree().get_first_node_in_group("drag_controller").set_held_document(self)

func _end_drag() -> void:
	_is_held = false
	z_index = Z_RESTING
	get_tree().get_first_node_in_group("drag_controller").release_document(self)

func show_face(f: Face) -> void:
	_current_face = f
	face_normal.visible    = (f == Face.NORMAL)
	face_uv.visible        = (f == Face.UV_REVEALED)
	event_label.visible    = (f == Face.NORMAL)
	uv_info_label.visible  = (f == Face.UV_REVEALED)

func on_tool_overlap(tool_name: String) -> void:
	if not _examined_tools.get(tool_name, false):
		if not DayManager.spend_focus(1):
			return
		_examined_tools[tool_name] = true
		EventBus.tool_used.emit(tool_name, 1)
		match tool_name:
			"uv_lamp":   EventBus.uv_lamp_activated.emit(self)
			"magnifier": EventBus.magnifier_activated.emit(self)
	show_face(Face.UV_REVEALED)

func on_tool_leave(_tool: String) -> void:
	pass
