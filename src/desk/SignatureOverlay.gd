extends Control

@onready var card_rect: TextureRect = $CardSignatureRect

var _dragging = false
var _offset = Vector2.ZERO

func activate(tip: Resource) -> void:
	if not DayManager.spend_focus(2):
		return
	if tip and tip.executive:
		card_rect.texture = tip.executive.signature_image
	visible = true
	EventBus.signature_overlay_activated.emit(tip)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed and card_rect.get_global_rect().has_point(event.position)
		if _dragging:
			_offset = card_rect.global_position - event.position
	if event is InputEventMouseMotion and _dragging:
		card_rect.global_position = event.position + _offset
	if event is InputEventKey and event.keycode == KEY_ENTER and event.pressed:
		visible = false
