extends Control

var selected_ticker: String = ""
var order_type: String = "LONG"
var position_size: float = 1000.0   # derived from _position_pct × balance
var leverage: float = 1.0

# Position size as a percentage of the current balance, set by the position slider.
# Sizing is the player's core risk decision (GDD §5.2/§5.3) — with a fixed $1000
# position the $2M debt was mathematically unreachable.
var _position_pct: float = 10.0

# Public-market state (GDD §5.6) — the always-open honest path.
var public_selected_ticker: String = ""

@onready var confidence_bar: ProgressBar = $TerminalUI/ConfidenceBar
@onready var execute_button: Button      = $TerminalUI/InsiderPanel/ExecuteButton
@onready var balance_label: Label        = $TerminalUI/TopBar/BalanceLabel
@onready var day_label: Label            = $TerminalUI/TopBar/DayLabel
@onready var ticker_label: Label         = $TerminalUI/InsiderPanel/TickerLabel
@onready var leverage_slider             = $TerminalUI/InsiderPanel/LeverageSlider
@onready var close_market_button: Button = $TerminalUI/CloseMarketButton
@onready var terminal_ui: Control        = $TerminalUI
@onready var position_label: Label       = $TerminalUI/PositionRow/PositionLabel
@onready var position_slider: HSlider    = $TerminalUI/PositionRow/PositionSlider

# Built programmatically in _ready (see _build_public_panel).
var _public_panel: VBoxContainer
var _chart_view: ChartView
var _public_info_label: Label
var _pdt_label: Label
var _public_buy_btn: Button
var _public_short_btn: Button

func _ready() -> void:
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.ticker_unlocked.connect(func(t): selected_ticker = t; _refresh_ui())
	# The selection must not survive the day: begin_day() wipes the approvals, so a
	# stale selected_ticker would re-enable EXECUTE forever after a single approval.
	EventBus.day_advanced.connect(func(_n): selected_ticker = "")
	EventBus.balance_changed.connect(_on_balance_changed)
	execute_button.pressed.connect(_on_execute)
	leverage_slider.leverage_changed.connect(set_leverage)
	position_slider.value_changed.connect(_on_position_pct_changed)
	close_market_button.pressed.connect(func(): DayManager.enter_phase(DayManager.PHASE_LEDGER))
	_build_public_panel()
	visible = false

func _on_phase_changed(p: String) -> void:
	visible = (p == DayManager.PHASE_TERMINAL)
	if visible:
		_refresh_ui()

# NOTE: The CRT-on-a-monitor presentation (SubViewport + crt.gdshader) is deferred to
# M6. For the slice the terminal UI renders directly; crt.gdshader stays in src/fx/ for
# later. When reintroduced, nest TerminalUI in a SubViewport and drive time_uniform here.

func set_leverage(value: float) -> void:
	leverage = clamp(value, 1.0, 5.0)

func _on_balance_changed(b: float) -> void:
	balance_label.text = "$" + str(snapped(b, 0.01))
	_update_position_size()

func _on_position_pct_changed(v: float) -> void:
	_position_pct = v
	_update_position_size()

func _update_position_size() -> void:
	position_size = maxf(0.0, snappedf(GameState.balance * _position_pct / 100.0, 1.0))
	position_label.text = "POSITION: $%d (%d%% of balance)" % [int(position_size), int(_position_pct)]

# --- Insider trade (has edge + confidence + Heat) --------------------------------

func _on_execute() -> void:
	if selected_ticker == "":
		return
	var confidence: float = GameState.ticker_confidence.get(selected_ticker, 0.5)
	var result = _resolve_trade(confidence)
	# The edge is single-use and the button locks during resolution — an unlocked
	# ticker could otherwise be re-executed for the identical (seeded) payout forever.
	GameState.consume_ticker(selected_ticker)
	execute_button.disabled = true
	EventBus.trade_executed.emit(result)
	await $ResolutionFX.play(result)
	selected_ticker = GameState.approved_tickers[0] if not GameState.approved_tickers.is_empty() else ""
	_refresh_ui()

func _resolve_trade(confidence: float) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	# Seeded for reproducibility (GODOT_PLAN §12), but unique per trade: the executed-
	# trade counter advances the seed so repeat trades don't replay the same outcome.
	rng.seed = GameState.day_number * 1000 + GameState.insider_trades_executed

	# The terminal places the order that matches the verified tip: a short tip is
	# traded as a SHORT, so the edge (positive mean) applies either way (GDD §5.3).
	order_type = "SHORT" if GameState.ticker_direction.get(selected_ticker, 1) < 0 else "LONG"
	var mean     = 0.15 * confidence
	var variance = 0.25 * (1.0 - confidence) + 0.05

	# Box-Muller normal sample — seeded so same day/position always resolves identically
	var u1 = max(rng.randf(), 0.0001)
	var u2 = rng.randf()
	var normal = sqrt(-2.0 * log(u1)) * cos(2.0 * PI * u2)
	var pct = mean + variance * normal

	# 10% chance the underlying intel was wrong — flip to a loss
	if rng.randf() < 0.10:
		pct = -abs(pct)

	# Leverage above 1x is borrowed money: the order books as a margin trade, which
	# accrues nightly interest in Economy and reads hotter to the regulator.
	var executed_type: String = ("MARGIN_" + order_type) if leverage > 1.0 else order_type

	return {
		"ticker":        selected_ticker,
		"order_type":    executed_type,
		"position":      position_size,
		"leverage":      leverage,
		"confidence":    confidence,
		"outcome_pct":   pct,
		"pl":            position_size * leverage * pct,
		"is_insider":    true,
	}

# --- Public market (no edge, ~0 Heat, PDT-throttled) -----------------------------

func _build_public_panel() -> void:
	_public_panel = VBoxContainer.new()
	_public_panel.position = Vector2(720.0, 120.0)
	_public_panel.custom_minimum_size = Vector2(700.0, 600.0)
	terminal_ui.add_child(_public_panel)

	var header := Label.new()
	header.text = "PUBLIC MARKET — no insider edge, low heat (the honest path)"
	_public_panel.add_child(header)

	_chart_view = ChartView.new()
	_chart_view.custom_minimum_size = Vector2(680.0, 240.0)
	_public_panel.add_child(_chart_view)

	_public_info_label = Label.new()
	_public_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_public_info_label.custom_minimum_size = Vector2(680.0, 0.0)
	_public_info_label.text = "Select a stock from the watchlist."
	_public_panel.add_child(_public_info_label)

	var watchlist := HBoxContainer.new()
	_public_panel.add_child(watchlist)
	for ticker in MarketSim.WATCHLIST:
		var btn := Button.new()
		btn.text = ticker
		btn.pressed.connect(_on_watchlist_selected.bind(ticker))
		watchlist.add_child(btn)

	_pdt_label = Label.new()
	_public_panel.add_child(_pdt_label)

	var order_row := HBoxContainer.new()
	_public_panel.add_child(order_row)
	_public_buy_btn = Button.new()
	_public_buy_btn.text = "BUY (LONG)"
	_public_buy_btn.disabled = true
	_public_buy_btn.pressed.connect(_on_public_execute.bind("LONG"))
	order_row.add_child(_public_buy_btn)
	_public_short_btn = Button.new()
	_public_short_btn.text = "SELL SHORT"
	_public_short_btn.disabled = true
	_public_short_btn.pressed.connect(_on_public_execute.bind("SHORT"))
	order_row.add_child(_public_short_btn)

func _on_watchlist_selected(ticker: String) -> void:
	public_selected_ticker = ticker
	_chart_view.load_ticker(ticker)
	_public_info_label.text = MarketSim.public_info(ticker)
	_refresh_public_controls()

func _on_public_execute(type: String) -> void:
	if public_selected_ticker == "":
		return
	if not MarketSim.can_day_trade(GameState.balance, GameState.day_number):
		_pdt_label.text = "PDT RULE: no day-trades left this week (account under $25k)."
		return
	var result = MarketSim.resolve_public_trade({
		"ticker":        public_selected_ticker,
		"order_type":    type,
		"position_size": position_size,
		"day":           GameState.day_number,
		"is_day_trade":  true,
	})
	result["ticker"] = public_selected_ticker
	EventBus.trade_executed.emit(result)
	$ResolutionFX.play(result)
	_refresh_public_controls()

func _refresh_public_controls() -> void:
	var has_ticker := public_selected_ticker != ""
	var can_trade := MarketSim.can_day_trade(GameState.balance, GameState.day_number)
	_public_buy_btn.disabled   = not (has_ticker and can_trade)
	_public_short_btn.disabled = not (has_ticker and can_trade)
	var remaining := MarketSim.day_trades_remaining(GameState.balance, GameState.day_number)
	if remaining < 0:
		_pdt_label.text = "Day-trades: unlimited (account ≥ $25k)."
	else:
		_pdt_label.text = "PDT: %d day-trade(s) left this week." % remaining

# --- Shared refresh --------------------------------------------------------------

func _refresh_ui() -> void:
	day_label.text = "DAY " + str(GameState.day_number) + " — MARKET OPEN"
	balance_label.text = "$" + str(snapped(GameState.balance, 0.01))
	_update_position_size()
	if selected_ticker == "":
		ticker_label.text = "No tickers unlocked — trade the public market →"
		execute_button.disabled = true
		confidence_bar.value = 0.0
	else:
		var confidence: float = GameState.ticker_confidence.get(selected_ticker, 0.5)
		order_type = "SHORT" if GameState.ticker_direction.get(selected_ticker, 1) < 0 else "LONG"
		confidence_bar.value = confidence * 100.0
		ticker_label.text = "Selected: %s  (%s, $%d, conf %d%%)" % [
			selected_ticker, order_type, int(position_size), int(confidence * 100.0)
		]
		execute_button.disabled = false
	_refresh_public_controls()
