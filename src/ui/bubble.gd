class_name Bubble
extends Node2D
## Texts from the Broker: a phone-coloured slip that types itself out over the window sill.

var lines: Array = []         # queued {text, hold, tone}
var text := ""
var shown := 0.0
var hold := 0.0
var sticky := false
var tone := "info"
var anchor := Vector2(331, 176)
var who := "BROKER"


func say(s: String, seconds := 5.0, t := "info") -> void:
	lines = [{"text": s, "hold": seconds, "tone": t, "who": "BROKER"}]
	_next()


func hint(s: String) -> void:
	if text == s and sticky: return
	lines = []
	text = s
	shown = 0.0
	sticky = true
	tone = "info"
	Sfx.play("phone_key", 0.5)


func clear_hint() -> void:
	if sticky:
		sticky = false
		text = ""


func _next() -> void:
	var l: Dictionary = lines.pop_front()
	text = l.text
	hold = l.hold
	tone = l.tone
	shown = 0.0
	sticky = false
	Sfx.play("phone_key", 0.6)


func _process(dt: float) -> void:
	if text != "":
		var before := int(shown)
		shown += dt * 55.0
		if int(shown) / 3 != before / 3 and shown < text.length(): Sfx.play("blip", 0.5, randf_range(0.9, 1.1))
		if not sticky and shown > text.length():
			hold -= dt
			if hold <= 0.0:
				text = ""
				if not lines.is_empty(): _next()
	queue_redraw()


func _draw() -> void:
	if text == "": return
	var w := 214.0
	var ls := Px.lines("fix5x8", text, w - 14)
	var h := ls.size() * 9 + 9
	var r := Rect2(anchor.x - w / 2, anchor.y - h - 6, w, h)
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.45))
	var bg := {"info": Px.LCD, "good": Color("9fe0a0"), "bad": Color("f0a08c")}[tone] as Color
	draw_rect(r, bg)
	Px.frame(self, r, Px.LCD_INK)
	draw_colored_polygon(PackedVector2Array([Vector2(anchor.x - 5, r.end.y - 1), Vector2(anchor.x + 5, r.end.y - 1), Vector2(anchor.x, r.end.y + 6)]), bg)
	var left := int(shown)
	for i in ls.size():
		Px.text(self, "fix5x8", r.position + Vector2(7, 5 + i * 9), ls[i].left(maxi(0, left)), Px.LCD_INK)
		left -= ls[i].length()
