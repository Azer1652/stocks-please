# Single arbiter for desk dragging — the topmost-pick ("PaperGetter") logic from
# GODOT_PLAN.md §5. Godot physics picking delivers a press to EVERY overlapping
# Area2D (the handled flag is not consulted between deliveries), so draggables never
# start moving themselves: they forward the press here and exactly one — the topmost
# under the cursor — gets grabbed. Release is handled globally in _input so a drag
# can never get stuck when the button is released over a Control (buttons, LineEdits)
# or outside the window.
extends Node

const Z_HELD := 100

var held: Node = null

func _ready() -> void:
	add_to_group("drag_controller")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_release()

# Called by every draggable that receives the physics-picked press; only the first
# call per press does anything, and it grabs the topmost draggable — not the caller.
func request_grab(point: Vector2) -> void:
	if held != null:
		return
	var best: Node = null
	for d in get_tree().get_nodes_in_group("draggable"):
		if not is_instance_valid(d) or d.is_queued_for_deletion():
			continue
		if not d.contains_point(point):
			continue
		if best == null or _is_above(d, best):
			best = d
	if best == null:
		return
	held = best
	if best.is_in_group("document"):
		_restack(best)
	best.begin_drag(point)

func _release() -> void:
	if held == null:
		return
	var node := held
	held = null
	node.end_drag()
	if not node.is_in_group("document"):
		return
	# A dropped document settles on top of the pile.
	node.z_index = _live_documents().size()
	for target in get_tree().get_nodes_in_group("drop_target"):
		if target is Area2D and node in target.get_overlapping_areas():
			target.document_dropped(node)
			return

# Higher z wins; ties go to the node drawn later (later in the scene tree).
func _is_above(a: Node, b: Node) -> bool:
	if a.z_index != b.z_index:
		return a.z_index > b.z_index
	return a.is_greater_than(b)

# Renormalize the rest of the pile to 0..n-1 (preserving current stacking) and put
# the grabbed document on top.
func _restack(doc: Node) -> void:
	var others := _live_documents().filter(func(d): return d != doc)
	others.sort_custom(func(a, b): return a.z_index < b.z_index)
	for i in others.size():
		others[i].z_index = i
	doc.z_index = Z_HELD

func _live_documents() -> Array:
	return get_tree().get_nodes_in_group("document").filter(
		func(d): return is_instance_valid(d) and not d.is_queued_for_deletion()
	)
