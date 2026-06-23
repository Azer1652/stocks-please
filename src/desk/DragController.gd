extends Node

var held_document: Node = null
var all_documents: Array[Node] = []

func _ready() -> void:
	add_to_group("drag_controller")

func register_document(doc: Node) -> void:
	all_documents.append(doc)

func set_held_document(doc: Node) -> void:
	held_document = doc
	# Drop any documents that have been shredded/approved (queue_free'd) so we never
	# touch a freed instance.
	all_documents = all_documents.filter(func(d): return is_instance_valid(d))
	var others = all_documents.filter(func(d): return d != doc)
	for i in others.size():
		others[i].z_index = i
	doc.z_index = 100

func release_document(doc: Node) -> void:
	if held_document == doc:
		held_document = null
	for target in get_tree().get_nodes_in_group("drop_target"):
		if target is Area2D and doc in target.get_overlapping_areas():
			target.document_dropped(doc)
			return
