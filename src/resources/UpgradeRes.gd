class_name UpgradeRes
extends Resource

enum Category { DESK, INFORMANT, MARKET, SECURITY }

@export var upgrade_id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var category: Category = Category.DESK
@export var cost: float = 0.0
@export var recurring_fee: float = 0.0       # added to Economy nightly if owned
@export var trust_gate: float = 0.0          # minimum broker_trust required to buy
@export var unlock_day: int = 1
# Each dict: {"system": "DayManager", "method": "focus_per_day", "delta": 3}
@export var effect_hooks: Array[Dictionary] = []
