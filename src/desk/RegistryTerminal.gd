extends Control

# M2: hardcoded lookup; M4: load from CompanyRes .tres files in res://data/companies/
const REGISTRY: Dictionary = {
	"MICRO": {"display_name": "Microa Therapeutics", "sector": "BIO",
	          "address": "14 Research Blvd, Suite 400"},
	"VNTX":  {"display_name": "Vantex Capital Group", "sector": "MID",
	          "address": "One Exchange Plaza, Floor 22"},
}

@onready var ticker_input: LineEdit  = $InputRow/TickerInput
@onready var company_label: Label    = $ResultPanel/CompanyNameLabel
@onready var ticker_label: Label     = $ResultPanel/TickerLabel
@onready var sector_label: Label     = $ResultPanel/SectorLabel
@onready var status_label: Label     = $StatusLabel

func _ready() -> void:
	ticker_input.text_submitted.connect(_on_lookup)

func _on_lookup(text: String) -> void:
	var ticker = text.strip_edges().to_upper()
	# An empty submit shouldn't cost anything — Focus is only spent on real queries.
	if ticker == "":
		status_label.text = "AWAITING QUERY"
		return
	if not DayManager.spend_focus(1):
		status_label.text = "OUT OF FOCUS"
		return
	if ticker in REGISTRY:
		var record = REGISTRY[ticker]
		company_label.text = record["display_name"]
		ticker_label.text  = "Ticker: " + ticker
		sector_label.text  = "Sector: " + record["sector"]
		status_label.text  = "RECORD RETRIEVED"
	else:
		company_label.text = ""
		ticker_label.text  = ""
		sector_label.text  = ""
		status_label.text  = "NOT FOUND — INVALID TICKER"
	ticker_input.text = ""
