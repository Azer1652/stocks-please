extends Node
## Read-only game content, loaded once from data/*.json. Autoload "Db".

var companies: Array = []
var by_id := {}
var signatures := {}
var rules: Array = []
var informants := {}
var events := {}
var headlines: Array = []
var fluff: Array = []
var upgrades: Array = []
var upgrade := {}
var anchors := {}
var anchors_chair := {}

const SECTOR_NAME := {"BIO": "Medicine", "TECH": "Technology", "SHIP": "Shipping", "ENRG": "Energy", "FOOD": "Food & Drink", "BANK": "Banking"}
const SECTORS := ["BIO", "TECH", "SHIP", "ENRG", "FOOD", "BANK"]


func _init() -> void:
	companies = _load("companies")
	for i in companies.size():
		companies[i].index = i
		by_id[companies[i].id] = companies[i]
	signatures = _load("signatures")
	rules = _load("rules")
	for i in _load("informants"):
		informants[i.id] = i
	events = _load("events")
	headlines = _load("headlines")
	fluff = _load("fluff")
	upgrades = _load("upgrades")
	for u in upgrades:
		upgrade[u.id] = u
	anchors = _load("anchors")
	anchors_chair = _load("anchors_chair")


func _load(n: String) -> Variant:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % n))
	assert(v != null, "data/%s.json is missing or invalid" % n)
	return v


func rules_on(day: int) -> Array:
	return rules.filter(func(r: Dictionary) -> bool: return int(r.day) <= day)


func rule_active(id: String, day: int) -> bool:
	return rules.any(func(r: Dictionary) -> bool: return r.id == id and int(r.day) <= day)


func rect(a: String, chair := false) -> Rect2:
	var r: Array = (anchors_chair if chair else anchors)[a]
	return Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])


## Every person who has ever signed for a company: 0 and 1 are current, 2 has left.
func officer(cid: String, i: int) -> Dictionary:
	var c: Dictionary = by_id[cid]
	return c.officers[i] if i < 2 else c.former
