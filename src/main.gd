extends Node
var port: SubViewport
var post: ShaderMaterial
func _ready() -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.stretch_shrink = 3
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	post = ShaderMaterial.new()
	post.shader = load("res://src/fx/post.gdshader")
	box.material = post
	add_child(box)
	port = SubViewport.new()
	port.snap_2d_transforms_to_pixel = true
	port.snap_2d_vertices_to_pixel = true
	port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	box.add_child(port)
	Game.begin("syndicate", 7)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("day="):
			while Game.day < int(a.substr(4)): Game.next_day()
	var room := Room.new()
	port.add_child(room)
	var m := Morning.new()
	m.setup(room)
	port.add_child(m)
	await get_tree().create_timer(0.6).timeout
	if Game.day > 1: m._pull()
	await get_tree().create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/029359854054/scratchpad/s_%d.png" % Game.day); port.get_texture().get_image().save_png("/tmp/claude-0/s/029359854054/scratchpad/raw_%d.png" % Game.day); print(port.size)
	m.registry.show_company(Game.tips[0].company)
	for p in m.items.get_children():
		if p is Paper and p.kind == "book":
			m.mouse = p.position + Vector2(5, 5); m._tap(p)
			if Game.day > 8: p.tab = "MARKS"
	m.tool = "torch" if Game.day > 8 else "pen"
	m.mouse = Vector2(498, 330)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/029359854054/scratchpad/s_%db.png" % Game.day)
	get_tree().quit()
