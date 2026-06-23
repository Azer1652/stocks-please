extends Control

@onready var list: VBoxContainer = $LineItemList
@onready var total_lbl: Label    = $TotalLabel
@onready var balance_lbl: Label  = $BalanceLabel
@onready var debt_lbl: Label     = $DebtLabel
@onready var pay_btn: Button     = $PayButton

var _items: Array = []

func _ready() -> void:
	EventBus.phase_changed.connect(_on_phase_changed)
	pay_btn.pressed.connect(_on_pay)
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

	total_lbl.text   = "TOTAL DUE: $" + str(snapped(abs(total), 0.01))
	balance_lbl.text = "AVAILABLE: $" + str(snapped(GameState.balance, 0.01))
	debt_lbl.text    = "REMAINING DEBT: $" + str(snapped(GameState.debt, 0.01))

func _on_pay() -> void:
	if not Economy.settle_invoice(_items):
		# Balance can't grow at the ledger, so an unpayable invoice is terminal.
		var t = create_tween().set_loops(3)
		t.tween_property(total_lbl, "modulate", Color(1.0, 0.0, 0.0), 0.1)
		t.tween_property(total_lbl, "modulate", Color(1.0, 1.0, 1.0), 0.1)
		await t.finished
		EventBus.phase_changed.emit("ENDING_MARGIN_CALLED")
