class_name Directory
extends View
## For fingers and gamepads: the Registry's list, leaned in to, every company on one screen and big enough for a thumb.

signal picked(cid: String)
signal closed

const COLS := 3
const BOX := Rect2(6, 6, 628, 348)
var visited := {}
var on_fax: Array = []        # names as printed on the open faxes, since this covers them


func paint() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.7))
	draw_rect(BOX, Px.CRT_BG)
	Px.frame(self, BOX, Px.CRT)
	Px.text(self, "fix8x13b", Vector2(18, 13), "EXCHANGE REGISTRY", Px.CRT)
	Px.text(self, "fix6x10", Vector2(18, 30), ("TAP A COMPANY" if Opts.touch else "CHOOSE A COMPANY") if on_fax.is_empty() else "THE FAX SAYS:  " + "  /  ".join(on_fax), Px.CRT_DIM if on_fax.is_empty() else Px.AMBER)
	button("close", Rect2(550, 12, 76, 28), "BACK", Px.AMBER, Px.CRT_BG, true, "fix8x13b")
	var list := Db.companies.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name < b.name)
	var rows := ceili(list.size() / float(COLS))
	var h := 300.0 / rows
	for i in list.size():
		var c: Dictionary = list[i]
		var r := Rect2(12 + (i / rows) * 207, 48 + (i % rows) * h, 202, h - 3)
		var hot := zone("co:" + c.id, r)
		draw_rect(r, Px.CRT if hot else Px.CRT_DARK)
		var ink := Px.CRT_BG if hot else (Px.CRT_DIM if visited.has(c.id) else Px.CRT)
		var y := r.position.y + floorf((r.size.y - 13) / 2.0)
		Px.text(self, "fix6x13", Vector2(r.position.x + 7, y), c.name, ink)
		Px.text(self, "fix6x13b", Vector2(r.end.x - 7, y), c.id, ink, 2)


func back_id() -> String:
	return "close"


func home() -> Vector2:
	return zones[1].rect.get_center() if zones.size() > 1 else AWAY


func pad(b: String) -> void:
	if b == "Y": closed.emit()


func clicked(id: String) -> void:
	if id == "close": closed.emit()
	elif id.begins_with("co:"): picked.emit(id.substr(3))
