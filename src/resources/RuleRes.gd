class_name RuleRes
extends Resource

@export var rule_id: String = ""              # "TICKER_EXACT", "FRESH_2D", etc.
@export var unlock_day: int = 1               # first day this rule applies
@export var sector_filter: String = ""        # "" = applies to all sectors
@export var rulebook_text: String = ""        # human-readable rule shown in the Rulebook
@export var discrepancy_type: String = ""     # which DISCREPANCY_* this rule catches
@export var is_active: bool = true
