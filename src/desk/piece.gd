class_name Piece
extends Node2D
## A quarter of a torn memo. Every piece shares the whole memo's coordinates, so the memo is mended
## exactly when all four sit at the same position.

var tip := {}
var poly := PackedVector2Array()
var group := 0
var paper: Paper
var size := Vector2(150, 176)
var lift := 0.0:
	set(v):
		lift = v
		queue_redraw()


static func tear(t: Dictionary) -> Array[Piece]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(t.id)
	var w := 150.0
	var h := 176.0
	var mid := Vector2(75 + rng.randi_range(-9, 9), 86 + rng.randi_range(-8, 8))
	var left := _rip(Vector2(0, mid.y + rng.randi_range(-7, 7)), mid, rng)
	var right := _rip(mid, Vector2(w, mid.y + rng.randi_range(-7, 7)), rng)
	var up := _rip(Vector2(mid.x + rng.randi_range(-7, 7), 0), mid, rng)
	var dn := _rip(mid, Vector2(mid.x + rng.randi_range(-7, 7), h), rng)
	var back := func(a: PackedVector2Array) -> PackedVector2Array:
		var b := a.duplicate()
		b.reverse()
		return b
	var polys: Array = [
		PackedVector2Array([Vector2.ZERO]) + up + back.call(left),
		up.duplicate() + right + PackedVector2Array([Vector2(w, 0)]),
		left.duplicate() + dn + PackedVector2Array([Vector2(0, h)]),
		dn.duplicate() + PackedVector2Array([Vector2(w, h)]) + back.call(right),
	]
	var out: Array[Piece] = []
	for i in 4:
		var p := Piece.new()
		p.tip = t
		p.poly = polys[i]
		p.group = i
		out.append(p)
	return out


static func _rip(a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	var n := int(a.distance_to(b) / 7.0)
	var side := (b - a).normalized().orthogonal()
	for i in range(1, n): out.append((a.lerp(b, float(i) / n) + side * rng.randf_range(-3.2, 3.2)).round())
	out.append(b)
	return out


func _ready() -> void:
	var clip := Polygon2D.new()
	clip.polygon = poly
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	add_child(clip)
	paper = Paper.make("memo", tip)
	paper.lift = 0.0
	clip.add_child(paper)


func contains(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p - position, poly)


func center() -> Vector2:
	var s := Vector2.ZERO
	for p in poly: s += p
	return s / poly.size()


func _draw() -> void:
	var o := Vector2(2, 3).lerp(Vector2(6, 9), lift)
	var sh := PackedVector2Array()
	for p in poly: sh.append(p + o)
	draw_colored_polygon(sh, Color(0, 0, 0, 0.36))
	var rim := PackedVector2Array()
	for p in poly: rim.append(p + Vector2(1, 1))
	draw_colored_polygon(rim, Color("fbf6e6"))
