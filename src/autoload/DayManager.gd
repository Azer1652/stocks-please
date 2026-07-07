extends Node

const PHASE_INBOX    = "INBOX"
const PHASE_TERMINAL = "TERMINAL"
const PHASE_LEDGER   = "LEDGER"
const PHASE_PHONE    = "PHONE"

var current_phase: String = ""

# Focus economy
var focus_per_day: int = 12
var focus_remaining: int = 12

# Phase-1 clock ("OFF", "RELAXED", "STANDARD", "STRICT")
var clock_mode: String = "STANDARD"
var clock_seconds_remaining: float = 0.0
const CLOCK_DURATIONS: Dictionary = {
	"OFF": INF, "RELAXED": 300.0, "STANDARD": 180.0, "STRICT": 90.0
}
var _clock_running: bool = false

func _ready() -> void:
	EventBus.invoice_settled.connect(_on_invoice_settled)
	EventBus.focus_exhausted.connect(_on_focus_exhausted)
	EventBus.raid_triggered.connect(_on_raid_triggered)

func _process(delta: float) -> void:
	if _clock_running and current_phase == PHASE_INBOX and clock_mode != "OFF":
		clock_seconds_remaining -= delta
		if clock_seconds_remaining <= 0.0:
			_clock_running = false
			_end_inbox_phase()

func start_day() -> void:
	GameState.begin_day()
	focus_remaining = focus_per_day
	_mature_pending_tips()
	enter_phase(PHASE_INBOX)

func enter_phase(phase: String) -> void:
	current_phase = phase
	EventBus.phase_changed.emit(phase)
	if phase == PHASE_INBOX:
		clock_seconds_remaining = CLOCK_DURATIONS[clock_mode]
		_clock_running = true

func spend_focus(amount: int) -> bool:
	if focus_remaining >= amount:
		focus_remaining -= amount
		EventBus.focus_spent.emit(amount, focus_remaining)
		if focus_remaining <= 0:
			EventBus.focus_exhausted.emit()
		return true
	return false

func advance_day() -> void:
	HeatSystem.decay()
	GameState.day_number += 1
	EventBus.day_advanced.emit(GameState.day_number)
	# If a win/fail ending fired, stop here — otherwise start_day() would re-enter INBOX
	# and clobber the ending screen.
	if _check_win_fail():
		return
	start_day()

func _end_inbox_phase() -> void:
	enter_phase(PHASE_TERMINAL)

func _on_invoice_settled() -> void:
	enter_phase(PHASE_PHONE)

func _on_focus_exhausted() -> void:
	if current_phase == PHASE_INBOX:
		_end_inbox_phase()

# Single entry point for endings: keeps current_phase in sync with the screen the
# player is looking at (emitting phase_changed from elsewhere let them drift apart)
# and stops the Phase-1 clock so it can't keep ticking behind the ending.
func trigger_ending(ending_id: String) -> void:
	current_phase = ending_id
	_clock_running = false
	EventBus.phase_changed.emit(ending_id)

func _on_raid_triggered() -> void:
	trigger_ending("ENDING_RAID")

func _mature_pending_tips() -> void:
	var day = GameState.day_number
	var still_pending: Array = []
	for tip in GameState.pending_tips:
		if tip.maturity_day <= day and day < tip.maturity_day + tip.window_days:
			GameState.approve_ticker(tip.company.ticker)
		elif day < tip.maturity_day:
			still_pending.append(tip)
	GameState.pending_tips = still_pending

# Returns true if an ending was triggered (so advance_day stops before starting a day).
func _check_win_fail() -> bool:
	if GameState.balance < 0.0:
		trigger_ending("ENDING_MARGIN_CALLED")
		return true
	elif GameState.debt <= 0.0 and GameState.act == 1:
		# Debt cleared = survived Act I (GDD §10). In this vertical slice that is the win
		# screen; a player who never touched an insider tip earns the Clean Hands variant.
		GameState.act = 2
		if GameState.is_ending_reachable("CLEAN_HANDS"):
			trigger_ending("ENDING_CLEAN_HANDS")
		else:
			trigger_ending("ENDING_ACT1_CLEARED")
		return true
	elif GameState.day_number > 30 and GameState.debt > 0.0:
		trigger_ending("ENDING_TERMINATED")
		return true
	return false
