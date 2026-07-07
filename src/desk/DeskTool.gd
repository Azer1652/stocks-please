# Shared draggable desk tool (magnifier / UV lamp — set tool_name per scene).
# Dragging is arbitrated by DragController exactly like documents, so tools resting
# on a document no longer co-drag it and can't get stuck to the cursor. While held,
# the tool notifies every document under it (GDD §4.5: tools reveal on overlap).
extends Area2D

@export var tool_name: String = "magnifier"

const RADIUS := 60.0   # matches the CircleShape2D pick shape
const Z_TOOL := 50

var _is_held := false
var _grab_offset := Vector2.ZERO

func _ready() -> void:
	z_index = Z_TOOL
	add_to_group("draggable")

func _input_event(_viewport, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var controller := get_tree().get_first_node_in_group("drag_controller")
		if controller:
			controller.request_grab(get_global_mouse_position())

func contains_point(point: Vector2) -> bool:
	return global_position.distance_to(point) <= RADIUS

func begin_drag(point: Vector2) -> void:
	_is_held = true
	_grab_offset = global_position - point

func end_drag() -> void:
	_is_held = false

func _process(_delta: float) -> void:
	if _is_held:
		global_position = get_global_mouse_position() + _grab_offset
		_notify_overlapping_documents()

func _notify_overlapping_documents() -> void:
	for area in get_overlapping_areas():
		if area.is_in_group("document") and area.has_method("on_tool_overlap"):
			area.on_tool_overlap(tool_name)
