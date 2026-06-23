extends Control

var selected_ticker: String = ""
var order_type: String = "LONG"
var position_size: float = 1000.0
var leverage: float = 1.0

@onready var confidence_bar: ProgressBar = $TerminalUI/ConfidenceBar
@onready var execute_button: Button      = $TerminalUI/InsiderPanel/ExecuteButton
@onready var balance_label: Label        = $TerminalUI/TopBar/BalanceLabel
@onready var day_label: Label            = $TerminalUI/TopBar/DayLabel

func _ready() -> void:
	EventBus.phase_changed.connect(func(p): visible = (p == DayManager.PHASE_TERMINAL))
	EventBus.ticker_unlocked.connect(func(t): selected_ticker = t; _refresh_ui())
	EventBus.balance_changed.connect(func(b): balance_label.text = "$" + str(snapped(b, 0.01)))
	execute_button.pressed.connect(_on_execute)
	visible = false

func _process(_delta: float) -> void:
	var mat = $MonitorSprite2D.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("time_uniform", Time.get_ticks_msec() / 1000.0)

func set_order_type(type: String) -> void:
	order_type = type

func set_leverage(value: float) -> void:
	leverage = clamp(value, 1.0, 5.0)

func _on_execute() -> void:
	if selected_ticker == "":
		return
	var result = _resolve_trade(0.75)  # M3: hardcoded confidence; M4: from Validator tracking
	EventBus.trade_executed.emit(result)
	$ResolutionFX.play(result)

func _resolve_trade(confidence: float) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = GameState.day_number * 1000 + GameState.approved_tickers.size()

	var mean     = 0.15 * confidence * (1.0 if order_type == "LONG" else -1.0)
	var variance = 0.25 * (1.0 - confidence) + 0.05

	# Box-Muller normal sample — seeded so same day/position always resolves identically
	var u1 = max(rng.randf(), 0.0001)
	var u2 = rng.randf()
	var normal = sqrt(-2.0 * log(u1)) * cos(2.0 * PI * u2)
	var pct = mean + variance * normal

	# 10% chance the underlying intel was wrong — flip to a loss
	if rng.randf() < 0.10:
		pct = -abs(pct)

	return {
		"ticker":        selected_ticker,
		"order_type":    order_type,
		"position":      position_size,
		"leverage":      leverage,
		"confidence":    confidence,
		"outcome_pct":   pct,
		"pl":            position_size * leverage * pct,
		"is_insider":    true,
		"perfect_timing": true,
	}

func _refresh_ui() -> void:
	confidence_bar.value = 75.0
	day_label.text = "DAY " + str(GameState.day_number) + " — MARKET OPEN"
	balance_label.text = "$" + str(snapped(GameState.balance, 0.01))
