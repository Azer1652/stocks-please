extends Node

# Stub — flesh out in M6 with real bus routing and adaptive layers.
# All game systems call AudioManager.play("event_name") and never play audio directly.

var tension_level: float = 0.0

func play(event: String) -> void:
	print("[AudioManager] play: ", event)

func set_tension(level: float) -> void:
	tension_level = clamp(level, 0.0, 1.0)
