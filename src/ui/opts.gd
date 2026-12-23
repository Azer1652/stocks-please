extends Node
## Player options, kept apart from the run. Autoload "Opts".

const PATH := "user://options.cfg"
const PAD_DEVICE := 77       # marks the mouse events that Pad makes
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
var pad := false             # or a gamepad was


func _ready() -> void:
	touch = DisplayServer.is_touchscreen_available()
	# Phones with 120 Hz screens would draw everything twice and run hot for it. (62, so a 60 Hz screen never skips.)
	if OS.has_feature("web") and touch: Engine.max_fps = 62
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in ["sound", "music", "clock", "calm", "hints", "fullscreen", "seen"]: set(k, c.get_value("o", k, get(k)))
	apply()


var _finger_down := false
var _finger_at := -9999


## Godot turns the first finger into a mouse and marks those events. Browsers report a moving finger a second
## time as a real mouse, unmarked and slightly ahead; that echo must not end touch.
func feel(ev: InputEventMouse) -> void:
	if ev.device == PAD_DEVICE: return
	var now := Time.get_ticks_msec()
	if ev.device == InputEvent.DEVICE_ID_EMULATION:
		touch = true
		pad = false
		if ev is InputEventMouseButton: _finger_down = ev.pressed
		_finger_at = now
		return
	if now - _finger_at < 700 or (_finger_down and ev is InputEventMouseMotion): return
	_finger_down = false
	if ev is InputEventMouseButton or ev.relative != Vector2.ZERO:
		touch = false
		if ev is InputEventMouseButton or ev.relative.length() > 2.0: pad = false


## Phones and gamepads: hold a paper up to read it, and open the full list instead of typing.
func leans() -> bool:
	return touch or pad


## "Click" on a desk, "tap" on a phone, "press A" on a gamepad.
func tap(cap := false) -> String:
	var w := "press A" if pad else ("tap" if touch else "click")
	if pad: return "Press A" if cap else w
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
