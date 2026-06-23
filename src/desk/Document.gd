extends Area2D

@export var tip_data: Resource = null

var _is_held: bool = false
var _grab_offset: Vector2 = Vector2.ZERO

const Z_RESTING = 0
const Z_HELD    = 100

# M2 face enum — NORMAL shows the default fax; UV_REVEALED shows hidden markings
enum Face { NORMAL, UV_REVEALED }
var _current_face: Face = Face.NORMAL

@onready var highlight: ColorRect = $HighlightRect
@onready var face_normal: Sprite2D = $FaceNormal
@onready var face_uv: Sprite2D     = $FaceUV

func _ready() -> void:
	add_to_group("document")
	mouse_entered.connect(func(): if not _is_held: highlight.visible = true)
	mouse_exited.connect(func(): highlight.visible = false)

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

# --- M2 face switching ---

func show_face(f: Face) -> void:
	_current_face = f
	face_normal.visible = (f == Face.NORMAL)
	face_uv.visible     = (f == Face.UV_REVEALED)

func on_tool_overlap(tool_name: String) -> void:
	if not DayManager.spend_focus(1):
		return
	match tool_name:
		"uv_lamp":
			show_face(Face.UV_REVEALED)
			EventBus.uv_lamp_activated.emit(self)
		"magnifier":
			show_face(Face.UV_REVEALED)
			EventBus.magnifier_activated.emit(self)

func on_tool_leave(_tool: String) -> void:
	show_face(Face.NORMAL)
