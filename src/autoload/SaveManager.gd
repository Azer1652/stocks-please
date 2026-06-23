extends Node

const SAVE_PATH = "user://save_slot_1.json"

func save() -> void:
	var data = {
		"version": 1,
		"day_number": GameState.day_number,
		"balance": GameState.balance,
		"debt": GameState.debt,
		"act": GameState.act,
		"path": GameState.path,
		"broker_trust": GameState.broker_trust,
		"insider_trades_executed": GameState.insider_trades_executed,
		"heat": HeatSystem.heat,
		"owned_upgrades": GameState.owned_upgrades,
		"unlocked_order_types": GameState.unlocked_order_types,
		"margin_borrowed": Economy.margin_borrowed,
	}
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()
		print("[SaveManager] Saved day ", GameState.day_number)

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return false
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if not data:
		return false
	GameState.day_number             = data.get("day_number", 1)
	GameState.balance                = data.get("balance", 25000.0)
	GameState.debt                   = data.get("debt", 2000000.0)
	GameState.act                    = data.get("act", 1)
	GameState.path                   = data.get("path", "UNDECIDED")
	GameState.broker_trust           = data.get("broker_trust", 50.0)
	GameState.insider_trades_executed = data.get("insider_trades_executed", 0)
	HeatSystem.heat                  = data.get("heat", 0.0)
	GameState.owned_upgrades         = data.get("owned_upgrades", [])
	GameState.unlocked_order_types   = data.get("unlocked_order_types", ["LONG"])
	Economy.margin_borrowed          = data.get("margin_borrowed", 0.0)
	print("[SaveManager] Loaded day ", GameState.day_number)
	return true
