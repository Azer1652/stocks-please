extends Control

@onready var rule_list: VBoxContainer = $Panel/ScrollContainer/RuleList

const CLOSED_X = 1920.0
const OPEN_X   = 1400.0

var _is_open = false

func _ready() -> void:
	position.x = CLOSED_X
	# Reload on every day advance so day-gated rules (ruleset creep, GDD §4.1) can
	# actually appear once rules move to data.
	EventBus.day_advanced.connect(_load_rules_for_day)
	_load_rules_for_day(GameState.day_number)

func _unhandled_input(event: InputEvent) -> void:
	# TAB slides the rulebook in/out during the INBOX phase only. Hidden nodes still
	# receive _unhandled_input, so gate on visibility or the book silently toggles
	# from other phases.
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	_is_open = not _is_open
	var tween = create_tween()
	var target_x = OPEN_X if _is_open else CLOSED_X
	tween.tween_property(self, "position:x", target_x, 0.3).set_ease(Tween.EASE_OUT)

func _load_rules_for_day(_day: int) -> void:
	for child in rule_list.get_children():
		child.queue_free()

	# M2: hardcoded rules; M4: load from RuleRes .tres files in res://data/rules/
	var rules = [
		{"id": "TICKER_EXACT",
		 "text": "The ticker symbol on the fax must match the Registry exactly. Case-sensitive."},
		{"id": "FRESH_2D",
		 "text": "A tip is stale if its issue date is more than 2 trading days before today. Shred stale tips."},
		{"id": "UV_SIGNATURE",
		 "text": "Under the UV LAMP every legitimate tip shows its executive signature block. NO SIGNATURE under UV = forgery — shred it."},
	]

	for rule in rules:
		var lbl = RichTextLabel.new()
		lbl.bbcode_enabled = true
		lbl.fit_content = true
		lbl.custom_minimum_size = Vector2(480.0, 0.0)
		lbl.text = "[b]" + rule["id"] + "[/b]\n" + rule["text"]
		rule_list.add_child(lbl)
		rule_list.add_child(HSeparator.new())
