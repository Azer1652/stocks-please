extends Control

@onready var title_label: Label   = $TitleLabel
@onready var body_label: Label    = $BodyLabel
@onready var restart_button: Button = $RestartButton

const WIN_COLOR  := Color(0.3, 1.0, 0.4)
const FAIL_COLOR := Color(1.0, 0.3, 0.3)

const ENDINGS: Dictionary = {
	"ENDING_RAID": {
		"title": "THE RAID",
		"body": "They come at 6 AM. Agent Doyle leads twelve agents through your door.\nYour career is over. Your freedom, negotiable.",
		"win": false,
	},
	"ENDING_MARGIN_CALLED": {
		"title": "MARGIN CALLED",
		"body": "The account hits zero at 4:47 AM.\nBrandt's men are more efficient than the SEC.",
		"win": false,
	},
	"ENDING_TERMINATED": {
		"title": "TERMINATED",
		"body": "Day 31. The debt is still there.\nBrandt's men are more punctual than markets.",
		"win": false,
	},
	"ENDING_ACT1_CLEARED": {
		"title": "ACT I — CLEARED",
		"body": "The $2,000,000 is paid. Brandt says nothing, which is how you know you survived.\nThe burner phone is already buzzing about bigger things.",
		"win": true,
	},
	"ENDING_CLEAN_HANDS": {
		"title": "CLEAN HANDS",
		"body": "Debt cleared — and not one insider tip ever reached your terminal.\nYou beat the market the hard way. You can sleep.",
		"win": true,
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
	MarketSim.reset()
	get_tree().reload_current_scene()

func show_ending(ending_id: String) -> void:
	visible = true
	var data = ENDINGS.get(ending_id, {
		"title": ending_id,
		"body": "An ending you haven't written yet.",
		"win": false,
	})
	title_label.text = data["title"]
	body_label.text  = data["body"]
	title_label.modulate = WIN_COLOR if data.get("win", false) else FAIL_COLOR
