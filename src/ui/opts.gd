extends Node
## Player options, kept apart from the run. Autoload "Opts".

const PATH := "user://options.cfg"
const CLOCKS := ["OFF", "RELAXED", "STANDARD", "STRICT"]
const CLOCK_RATE := {"OFF": 0.0, "RELAXED": 0.15, "STANDARD": 0.30, "STRICT": 0.50}   # game minutes per real second

var sound := 0.8
var music := 0.6
var clock := "STANDARD"
var calm := false            # no flashes, no shake
var hints := true
var fullscreen := true
var seen: Array = []         # endings reached, ever
var touch := false           # a finger was the last thing to point at the game; not saved


func _ready() -> void:
	touch = DisplayServer.is_touchscreen_available()
	# Phones with 120 Hz screens would draw everything twice and run hot for it. (62, so a 60 Hz screen never skips.)
	if OS.has_feature("web") and touch: Engine.max_fps = 62
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in ["sound", "music", "clock", "calm", "hints", "fullscreen", "seen"]: set(k, c.get_value("o", k, get(k)))
	apply()


## Godot turns the first finger into a mouse and marks those events.
func feel(ev: InputEventMouse) -> void:
	if ev.device == InputEvent.DEVICE_ID_EMULATION: touch = true
	elif ev is InputEventMouseButton or ev.relative != Vector2.ZERO: touch = false


## "Click" on a desk, "tap" on a phone.
func tap(cap := false) -> String:
	var w := "tap" if touch else "click"
	return w.capitalize() if cap else w


func store() -> void:
	var c := ConfigFile.new()
	for k: String in ["sound", "music", "clock", "calm", "hints", "fullscreen", "seen"]: c.set_value("o", k, get(k))
	c.save(PATH)
	apply()


func saw(ending: String) -> void:
	if not ending in seen: seen.append(ending)
	store()


func apply() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web") or "--windowed" in OS.get_cmdline_user_args(): return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
