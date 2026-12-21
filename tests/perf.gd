extends Node
## CPU time per frame (run with --headless, so no GPU time) for the busiest screens (drawing is immediate-mode, so this is worth watching).
func _ready() -> void:
	Opts.clock = "OFF"
	Opts.music = 0.0
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	var main: Node = load("res://src/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	Game.begin("syndicate", 7)
	while Game.day < 15: Game.next_day()
	main.morning()
	while main.phase != "morning" or main._busy: await get_tree().process_frame
	var m: Morning = main.stage
	m._pull(); m._pull()
	m.tool = "torch"
	m.mouse = Vector2(450, 300)
	await sample("desk, two packets, lamp on")
	m.tool = ""
	await sample("desk, no lamp")
	main.terminal()
	while main.phase != "terminal" or main._busy: await get_tree().process_frame
	var t: Terminal = main.stage
	t.speed = 2
	while not t.m.over(): await get_tree().process_frame
	await sample("terminal, full day on the chart")
	get_tree().quit()
func sample(what: String) -> void:
	await get_tree().create_timer(0.5).timeout
	var t := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - t < 2_000_000:
		await get_tree().process_frame
		n += 1
	print("%s: %.2f ms a frame" % [what, 2000.0 / n])
