extends Node
## Sound. Autoload "Sfx". One-shots by name, plus crossfading beds for music, rain and dread.

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _beds := {}
var _cache := {}
var _last := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in 20:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	if Opts.sound <= 0.0: return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -99)) < 18: return
	_last[n] = now
	if not _cache.has(n): _cache[n] = load("res://assets/audio/%s.wav" % n)
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _cache[n]
	p.volume_db = linear_to_db(maxf(0.0001, vol * Opts.sound))
	p.pitch_scale = pitch
	p.play()


## Set a looping bed's level (0 stops it). Beds: rain, drone, waves, mus_*.
func bed(n: String, level: float, speed := 0.6) -> void:
	if not _beds.has(n):
		if level <= 0.0: return
		var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
		s.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		_beds[n] = {"p": p, "now": 0.0, "want": 0.0, "speed": speed}
	_beds[n].want = level
	_beds[n].speed = speed


## Switch music track; "" for silence.
func music(n: String, level := 1.0) -> void:
	for k: String in ["mus_desk", "mus_market", "mus_night", "mus_dawn"]: bed(k, level if k == n else 0.0)


func _process(dt: float) -> void:
	for n: String in _beds:
		var b: Dictionary = _beds[n]
		b.now = move_toward(b.now, b.want, dt * b.speed)
		var v: float = b.now * (Opts.music if n.begins_with("mus_") else Opts.sound)
		if v <= 0.001:
			if b.p.playing: b.p.stop()
			continue
		if not b.p.playing: b.p.play()
		b.p.volume_db = linear_to_db(v)
