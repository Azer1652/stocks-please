extends Area2D

var _is_held = false
var _grab_offset = Vector2.ZERO

func _input_event(_viewport, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_is_held = event.pressed
		if _is_held:
			_grab_offset = global_position - get_global_mouse_position()

func _process(_delta: float) -> void:
	if _is_held:
		global_position = get_global_mouse_position() + _grab_offset
		_notify_overlapping_documents()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_restore_documents()

func _notify_overlapping_documents() -> void:
	for area in get_overlapping_areas():
		if area.is_in_group("document") and area.has_method("on_tool_overlap"):
			area.on_tool_overlap("magnifier")

func _restore_documents() -> void:
	for area in get_overlapping_areas():
		if area.is_in_group("document") and area.has_method("on_tool_leave"):
			area.on_tool_leave("magnifier")
