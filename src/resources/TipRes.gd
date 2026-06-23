class_name TipRes
extends Resource

@export var company: CompanyRes = null
@export var executive: ExecutiveRes = null
@export var direction: int = 1                  # +1 = long, -1 = short
@export var event_text: String = ""             # "FDA approval expected Tuesday"
@export var issued_day: int = 1
@export var maturity_day: int = 1               # day the trade window opens
@export var window_days: int = 1                # how many days the window stays open
@export var chain_id: String = ""               # "" = standalone; shared ID for multi-day chains
@export var chain_part: int = 0
@export var chain_total: int = 1
@export var display_ticker: String = ""         # if set, overrides company.ticker on the fax (used for TICKER_SPOOF)
@export var discrepancies: Array[String] = []   # empty = clean tip
@export var is_sting: bool = false
@export var informant: Resource = null          # InformantRes
@export var true_confidence: float = 1.0        # set by Validator as player verifies
