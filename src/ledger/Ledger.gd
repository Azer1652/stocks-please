extends Control

# Fraction of the current balance offered per optional debt payment. Repeatable —
# the player chooses lump or chunks (GDD §6.2); it is never a forced invoice item.
const INSTALLMENT_FRACTION: float = 0.25

@onready var list: VBoxContainer = $LineItemList
@onready var total_lbl: Label    = $TotalLabel
@onready var balance_lbl: Label  = $BalanceLabel
@onready var debt_lbl: Label     = $DebtLabel
@onready var pay_btn: Button     = $PayButton
@onready var installment_btn: Button = $InstallmentButton

var _items: Array = []
var _required_total: float = 0.0

func _ready() -> void:
	EventBus.phase_changed.connect(_on_phase_changed)
	pay_btn.pressed.connect(_on_pay)
	installment_btn.pressed.connect(_on_pay_installment)
	visible = false

func _on_phase_changed(phase: String) -> void:
	visible = (phase == DayManager.PHASE_LEDGER)
	if visible:
		_build()

func _build() -> void:
	for c in list.get_children():
		c.queue_free()

	_items = Economy.build_invoice(GameState.day_number)
	var total: float = 0.0

	for item in _items:
		var row = HBoxContainer.new()
		var lbl = Label.new()
		lbl.text = item["label"]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var amt = Label.new()
		amt.text = "$" + str(snapped(abs(item["amount"]), 0.01))
		amt.modulate = Color(1.0, 0.3, 0.3)
		row.add_child(lbl)
		row.add_child(amt)
		list.add_child(row)
		total += item["amount"]

	_required_total = abs(total)
	total_lbl.text = "TOTAL DUE: $" + str(snapped(_required_total, 0.01))
	_refresh_labels()

func _refresh_labels() -> void:
	balance_lbl.text = "AVAILABLE: $" + str(snapped(GameState.balance, 0.01))
	debt_lbl.text    = "REMAINING DEBT: $" + str(snapped(GameState.debt, 0.01))
	var chunk := _installment_chunk()
	installment_btn.visible = GameState.debt > 0.0
	installment_btn.text = "PAY $%s TOWARD DEBT (optional, repeatable)" % str(snapped(chunk, 1.0))
	# Never let an optional payment make the required invoice unpayable.
	installment_btn.disabled = chunk <= 0.0 or (GameState.balance - chunk) < _required_total

func _installment_chunk() -> float:
	return minf(GameState.balance * INSTALLMENT_FRACTION, GameState.debt)

func _on_pay_installment() -> void:
	var chunk := _installment_chunk()
	if chunk <= 0.0 or (GameState.balance - chunk) < _required_total:
		return
	if GameState.subtract_balance(chunk):
		GameState.reduce_debt(chunk)
	_refresh_labels()

func _on_pay() -> void:
	if not Economy.settle_invoice(_items):
		# Balance can't grow at the ledger, so an unpayable invoice is terminal.
		var t = create_tween().set_loops(3)
		t.tween_property(total_lbl, "modulate", Color(1.0, 0.0, 0.0), 0.1)
		t.tween_property(total_lbl, "modulate", Color(1.0, 1.0, 1.0), 0.1)
		await t.finished
		EventBus.phase_changed.emit("ENDING_MARGIN_CALLED")
