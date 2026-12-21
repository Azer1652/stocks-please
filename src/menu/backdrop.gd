class_name Backdrop
extends Node2D
## A full-screen still. "chair_*" pictures have a hole for the window, so the city and rain go behind.

var still: Sprite2D
var mat: ShaderMaterial


static func of(art: String, city := "") -> Backdrop:
	var b := Backdrop.new()
	b.show_behind_parent = true
	if city != "":
		var c := Sprite2D.new()
		c.centered = false
		c.texture = Px.tex("city_" + city)
		c.position = Vector2(228, 0)
		b.mat = ShaderMaterial.new()
		b.mat.shader = load("res://src/fx/rain.gdshader")
		b.mat.set_shader_parameter("px", Vector2(240, 200))
		b.mat.set_shader_parameter("heavy", 0.6)
		c.material = b.mat
		b.add_child(c)
	b.still = Sprite2D.new()
	b.still.centered = false
	b.still.texture = Px.tex(art)
	b.add_child(b.still)
	return b


static func glass(r: Rect2) -> ColorRect:
	var g := ColorRect.new()
	g.position = r.position
	g.size = r.size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://src/fx/crt.gdshader")
	m.set_shader_parameter("px", r.size)
	g.material = m
	return g
