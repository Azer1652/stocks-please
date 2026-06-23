extends Control

@onready var title_label: Label   = $TitleLabel
@onready var body_label: Label    = $BodyLabel
@onready var restart_button: Button = $RestartButton

const ENDINGS: Dictionary = {
	"ENDING_RAID": {
		"title": "THE RAID",
		"body": "They come at 6 AM. Agent Doyle leads twelve agents through your door.\nYour career is over. Your freedom, negotiable.",
	},
	"ENDING_MARGIN_CALLED": {
		"title": "MARGIN CALLED",
		"body": "The account hits zero at 4:47 AM.\nBrandt's men are more efficient than the SEC.",
	},
	"ENDING_TERMINATED": {
		"title": "TERMINATED",
		"body": "Day 31. The debt is still there.\nBrandt's men are more punctual than markets.",
	},
}

func _ready() -> void:
	visible = false
	restart_button.pressed.connect(_on_restart)

func _on_restart() -> void:
	# Autoloads persist across reload_current_scene(), so wipe run state first.
	GameState.reset()
	HeatSystem.reset()
	Economy.reset()
	get_tree().reload_current_scene()

func show_ending(ending_id: String) -> void:
	visible = true
	var data = ENDINGS.get(ending_id, {
		"title": ending_id,
		"body": "An ending you haven't written yet.",
	})
	title_label.text = data["title"]
	body_label.text  = data["body"]
