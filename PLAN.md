# STOCKS, PLEASE — Godot 4.4 Implementation Plan (M0–M3)

## Context

**STOCKS, PLEASE** is a document-verification puzzle × financial-crime thriller being built in Godot 4.4 (GDScript). The player is a disgraced hedge fund analyst with a $2M debt to repay in 30 days using insider trading tips. No code exists yet — only design documents (`GDD.md`, `GODOT_PLAN.md`). This plan covers M0 through M3 (the "is it fun?" vertical slice gate).

**Three daily phases:**
1. **INBOX** — Verify/reject fax tips using desk tools (Focus points limit actions)
2. **TERMINAL** — Place trades on approved tickers; slot-machine resolution animation
3. **LEDGER** — Pay rent, fees, debt; fail if balance goes negative

**Critical path:** M1→M2→M3. Do not build content (M4) or art polish (M6) until M3 proves the loop is fun.

---

## M0 — Project Setup (2–3 days)

### Step 1: Create the Project

1. Open Godot 4.4 → **New Project** → name `stocks-please` → path `/home/user/stocks-please`
2. Renderer: **Forward+** (needed for full-screen CRT shader)
3. **Project → Project Settings → Display → Window:**
   - Size Width: `1920`, Height: `1080`
   - Stretch Mode: `canvas_items`, Aspect: `expand`
4. Application → Config → Name: `STOCKS, PLEASE`

### Step 2: Create Folder Structure

In the **FileSystem** dock, right-click `res://` → New Folder to create:

```
res://
├── addons/
├── assets/
│   ├── documents/   ├── desk/   ├── crt/   ├── audio/   └── fonts/
├── data/
│   ├── companies/   ├── executives/   ├── rules/
│   ├── informants/  ├── upgrades/     ├── events/   └── days/
├── src/
│   ├── autoload/    ├── resources/    ├── desk/
│   ├── terminal/    ├── ledger/       ├── phone/
│   ├── ui/          └── fx/
└── tests/
```

### Step 3: Install GUT Testing

1. **AssetLib** tab → Search "GUT" → Install "Gut - Godot Unit Testing" by bitwes
2. **Project → Project Settings → Plugins** → Enable **GUT**

### Step 4: Create Autoload Scripts

Create each file in `res://src/autoload/`. **Order matters** — EventBus must load first.

#### `EventBus.gd` — Pure signal declarations (create FIRST)

```gdscript
# res://src/autoload/EventBus.gd
extends Node

# Phase signals
signal phase_changed(new_phase: String)
signal day_advanced(day_number: int)
signal focus_spent(amount: int, remaining: int)
signal focus_exhausted()

# Tip / verification signals
signal tip_approved(tip: Resource)
signal tip_shredded(tip: Resource)
signal discrepancy_found(tip: Resource, discrepancy_id: String)
signal magnifier_activated(document: Node)
signal uv_lamp_activated(document: Node)
signal signature_overlay_activated(tip: Resource)
signal tool_used(tool_name: String, cost: int)

# Trade signals
signal trade_executed(result: Dictionary)
signal ticker_unlocked(ticker: String)

# Economy signals
signal balance_changed(new_balance: float)
signal debt_changed(new_debt: float)
signal invoice_generated(line_items: Array)
signal invoice_settled()
signal bribe_skipped(informant_name: String)

# Heat signals
signal heat_changed(new_value: float)
signal heat_band_changed(new_band: String)
signal audit_triggered()
signal raid_triggered()

# Shop signals
signal upgrade_purchased(upgrade_id: String)
```

#### `GameState.gd` — Single source of truth for all persistent data

```gdscript
# res://src/autoload/GameState.gd
extends Node

# Economy
var balance: float = 25000.0
var debt: float = 2000000.0
var day_number: int = 1

# Campaign state
var act: int = 1
var path: String = "UNDECIDED"       # "UNDECIDED", "SYNDICATE", "STRAIGHT"
var insider_trades_executed: int = 0  # clean-hands gate

# Relationship meters
var broker_trust: float = 50.0       # 0–100

# Progression
var unlocked_order_types: Array[String] = ["LONG"]
var unlocked_tiers: Array[int] = [1]
var owned_upgrades: Array[String] = []

# Pending board (future-dated tips)
var pending_tips: Array = []
var board_capacity: int = 4

# Day state (reset each day)
var approved_tickers: Array[String] = []

func _ready() -> void:
    EventBus.trade_executed.connect(_on_trade_executed)

func add_balance(amount: float) -> void:
    balance += amount
    EventBus.balance_changed.emit(balance)

func subtract_balance(amount: float) -> bool:
    if balance >= amount:
        balance -= amount
        EventBus.balance_changed.emit(balance)
        return true
    return false

func reduce_debt(amount: float) -> void:
    debt = max(0.0, debt - amount)
    EventBus.debt_changed.emit(debt)

func approve_ticker(ticker: String) -> void:
    if ticker not in approved_tickers:
        approved_tickers.append(ticker)
        EventBus.ticker_unlocked.emit(ticker)

func begin_day() -> void:
    approved_tickers.clear()

func pin_tip(tip: Resource) -> bool:
    if pending_tips.size() >= board_capacity:
        return false
    pending_tips.append(tip)
    return true

func _on_trade_executed(result: Dictionary) -> void:
    if result.get("is_insider", false):
        insider_trades_executed += 1

func is_ending_reachable(ending_id: String) -> bool:
    match ending_id:
        "CLEAN_HANDS": return insider_trades_executed == 0
        "KINGPIN": return balance >= 50000000.0 and "shell_company" in owned_upgrades
        _: return true
```

#### `HeatSystem.gd` — Heat meter 0–100

```gdscript
# res://src/autoload/HeatSystem.gd
extends Node

var heat: float = 0.0
const MAX_HEAT: float = 100.0

const HEAT_SOURCES: Dictionary = {
    "trade_long":          2.0,
    "trade_short":         4.0,
    "trade_margin":        6.0,
    "trade_options":      10.0,
    "perfect_timing":      8.0,
    "bribe_skipped":       5.0,
    "sting_triggered":    30.0,
    "win_streak":          3.0,
    "decoy_trade":        -15.0,
    "day_passive_decay":   -5.0,
}

const BANDS: Array = [
    {"name": "LOW",      "min": 0.0,  "max": 25.0},
    {"name": "ELEVATED", "min": 25.0, "max": 50.0},
    {"name": "HIGH",     "min": 50.0, "max": 75.0},
    {"name": "CRITICAL", "min": 75.0, "max": 90.0},
    {"name": "MAXIMUM",  "min": 90.0, "max": 100.0},
]

var _previous_band: String = "LOW"

func _ready() -> void:
    EventBus.bribe_skipped.connect(func(_n): add_heat("bribe_skipped"))
    EventBus.trade_executed.connect(_on_trade_executed)

func add_heat(source: String, override_amount: float = -1.0) -> void:
    var amount = override_amount if override_amount >= 0.0 else HEAT_SOURCES.get(source, 0.0)
    heat = clamp(heat + amount, 0.0, MAX_HEAT)
    EventBus.heat_changed.emit(heat)
    _check_band_change()
    if heat >= MAX_HEAT:
        EventBus.raid_triggered.emit()
    elif heat >= 75.0 and _previous_band not in ["CRITICAL", "MAXIMUM"]:
        EventBus.audit_triggered.emit()

func decay() -> void:
    add_heat("day_passive_decay")

func band() -> String:
    for b in BANDS:
        if heat >= b["min"] and heat < b["max"]:
            return b["name"]
    return "MAXIMUM"

func _check_band_change() -> void:
    var current = band()
    if current != _previous_band:
        _previous_band = current
        EventBus.heat_band_changed.emit(current)

func _on_trade_executed(result: Dictionary) -> void:
    var src = "trade_" + result.get("order_type", "long").to_lower()
    add_heat(src)
    if result.get("perfect_timing", false):
        add_heat("perfect_timing")
```

#### `DayManager.gd` — FSM driving the game loop

```gdscript
# res://src/autoload/DayManager.gd
extends Node

const PHASE_INBOX    = "INBOX"
const PHASE_TERMINAL = "TERMINAL"
const PHASE_LEDGER   = "LEDGER"
const PHASE_PHONE    = "PHONE"

var current_phase: String = ""

# Focus economy
var focus_per_day: int = 12
var focus_remaining: int = 12

# Phase-1 clock (tunable: "OFF", "RELAXED", "STANDARD", "STRICT")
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
    _check_win_fail()
    start_day()

func _end_inbox_phase() -> void:
    enter_phase(PHASE_TERMINAL)

func _on_invoice_settled() -> void:
    enter_phase(PHASE_PHONE)

func _on_focus_exhausted() -> void:
    if current_phase == PHASE_INBOX:
        _end_inbox_phase()

func _on_raid_triggered() -> void:
    EventBus.phase_changed.emit("ENDING_RAID")

func _mature_pending_tips() -> void:
    var day = GameState.day_number
    var still_pending: Array = []
    for tip in GameState.pending_tips:
        if tip.maturity_day <= day and day < tip.maturity_day + tip.window_days:
            GameState.approve_ticker(tip.company.ticker)
        elif day < tip.maturity_day:
            still_pending.append(tip)
    GameState.pending_tips = still_pending

func _check_win_fail() -> void:
    if GameState.balance < 0.0:
        EventBus.phase_changed.emit("ENDING_MARGIN_CALLED")
    elif GameState.day_number > 30 and GameState.debt > 0.0:
        EventBus.phase_changed.emit("ENDING_TERMINATED")
    elif GameState.debt <= 0.0 and GameState.act == 1:
        GameState.act = 2
```

#### `Economy.gd` — Invoice and trade P&L

```gdscript
# res://src/autoload/Economy.gd
extends Node

const DAILY_RENT:          float = 1200.0
const DAILY_TERMINAL_FEE:  float = 800.0
const MARGIN_INTEREST_RATE: float = 0.015

var margin_borrowed: float = 0.0

func _ready() -> void:
    EventBus.trade_executed.connect(_on_trade_executed)

func build_invoice(_day: int) -> Array:
    var items: Array = []
    items.append({"label": "Daily Rent",      "amount": -DAILY_RENT})
    items.append({"label": "Terminal & Data", "amount": -DAILY_TERMINAL_FEE})
    if margin_borrowed > 0.0:
        var interest = margin_borrowed * MARGIN_INTEREST_RATE
        items.append({"label": "Margin Interest", "amount": -interest})
    if GameState.debt > 0.0:
        var suggested = min(GameState.balance * 0.1, GameState.debt)
        items.append({"label": "Debt Installment (suggested)", "amount": -suggested, "is_debt": true})
    return items

func settle_invoice(paid_items: Array) -> bool:
    var total: float = 0.0
    for item in paid_items:
        total += item["amount"]
    if GameState.subtract_balance(-total):
        for item in paid_items:
            if item.get("is_debt", false):
                GameState.reduce_debt(-item["amount"])
        EventBus.invoice_settled.emit()
        return true
    return false

func _on_trade_executed(result: Dictionary) -> void:
    GameState.add_balance(result.get("pl", 0.0))
    var order = result.get("order_type", "LONG")
    if order in ["MARGIN_LONG", "MARGIN_SHORT"]:
        margin_borrowed = result.get("position", 0.0) * (result.get("leverage", 1.0) - 1.0)
    else:
        margin_borrowed = 0.0
```

#### Stub autoloads (flesh out later)

```gdscript
# res://src/autoload/MarketSim.gd
extends Node
var _rng := RandomNumberGenerator.new()
var _price_series: Dictionary = {}
func initialize(seed: int) -> void: _rng.seed = seed
func get_prices(ticker: String, count: int = 30) -> Array[float]:
    if ticker not in _price_series: _generate_series(ticker, count)
    return _price_series[ticker]
func _generate_series(ticker: String, count: int) -> void:
    var series: Array[float] = []
    var price = _rng.randf_range(10.0, 200.0)
    for i in count:
        price += _rng.randf_range(-price * 0.03, price * 0.03)
        series.append(max(0.01, price))
    _price_series[ticker] = series
func resolve_public_trade(order: Dictionary) -> Dictionary:
    var variance = _rng.randf_range(-0.05, 0.05)
    return {"pl": order.get("position_size", 0.0) * variance, "is_insider": false, "order_type": order.get("order_type", "LONG")}

# res://src/autoload/AudioManager.gd
extends Node
func play(event: String) -> void: print("[AudioManager] play: ", event)

# res://src/autoload/SaveManager.gd
extends Node
const SAVE_PATH = "user://save_slot_1.json"
func save() -> void:
    var data = {"version": 1, "day_number": GameState.day_number, "balance": GameState.balance,
        "debt": GameState.debt, "act": GameState.act, "heat": HeatSystem.heat,
        "insider_trades_executed": GameState.insider_trades_executed,
        "owned_upgrades": GameState.owned_upgrades}
    var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f: f.store_string(JSON.stringify(data, "\t")); f.close()
func load_game() -> bool:
    if not FileAccess.file_exists(SAVE_PATH): return false
    var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
    if not f: return false
    var data = JSON.parse_string(f.get_as_text()); f.close()
    if not data: return false
    GameState.day_number = data.get("day_number", 1)
    GameState.balance = data.get("balance", 25000.0)
    GameState.debt = data.get("debt", 2000000.0)
    HeatSystem.heat = data.get("heat", 0.0)
    return true
```

### Step 5: Register Autoloads

**Project → Project Settings → Autoload tab.** Add in this exact order (EventBus first):

| Node Name      | Path                                   |
|----------------|----------------------------------------|
| `EventBus`     | `res://src/autoload/EventBus.gd`       |
| `GameState`    | `res://src/autoload/GameState.gd`      |
| `HeatSystem`   | `res://src/autoload/HeatSystem.gd`     |
| `Economy`      | `res://src/autoload/Economy.gd`        |
| `DayManager`   | `res://src/autoload/DayManager.gd`     |
| `MarketSim`    | `res://src/autoload/MarketSim.gd`      |
| `AudioManager` | `res://src/autoload/AudioManager.gd`   |
| `SaveManager`  | `res://src/autoload/SaveManager.gd`    |

### Step 6: First GUT Test

Create `res://tests/test_economy.gd`:

```gdscript
extends GutTest

func test_invoice_has_rent() -> void:
    GameState.debt = 2000000.0; GameState.balance = 25000.0; Economy.margin_borrowed = 0.0
    var items = Economy.build_invoice(1)
    var labels = items.map(func(i): return i["label"])
    assert_has(labels, "Daily Rent")
    assert_has(labels, "Terminal & Data")

func test_balance_unchanged_on_insufficient_subtract() -> void:
    GameState.balance = 100.0
    assert_false(GameState.subtract_balance(200.0))
    assert_eq(GameState.balance, 100.0)

func test_heat_clamps_at_100() -> void:
    HeatSystem.heat = 90.0
    HeatSystem.add_heat("sting_triggered")
    assert_eq(HeatSystem.heat, 100.0)
```

Run via **Project → Tools → GUT → Run All**. All 3 must pass.

### M0 Done When
- Project opens without errors in Output panel
- Print `GameState.balance` in a test scene → outputs `25000`
- GUT: 3/3 tests pass

---

## M1 — Drag Prototype (1 week)

Goal: paper that *feels right* to drag. No game logic yet.

### Document.tscn Node Tree

Create **Scene → New Scene**, root type **Area2D**, name `Document`:

```
Document (Area2D)          ← Document.gd; Input Pickable: ON; Collision Layer: 2; Mask: 0
├── Sprite2D               ← placeholder fax texture
├── CollisionShape2D       ← RectangleShape2D, size Vector2(300, 420)
└── HighlightRect (ColorRect)  ← Color white @ 0.15 alpha; visible = false
```

### `Document.gd`

```gdscript
# res://src/desk/Document.gd
extends Area2D

@export var tip_data: Resource = null

var _is_held: bool = false
var _grab_offset: Vector2 = Vector2.ZERO

const Z_RESTING = 0
const Z_HELD    = 100

@onready var highlight: ColorRect = $HighlightRect

func _ready() -> void:
    mouse_entered.connect(func(): highlight.visible = not _is_held)
    mouse_exited.connect(func(): highlight.visible = false)

func _input_event(_viewport, event: InputEvent, _shape_idx: int) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed: _begin_drag()
        else: _end_drag()

func _process(_delta: float) -> void:
    if _is_held:
        global_position = get_global_mouse_position() + _grab_offset

func _begin_drag() -> void:
    _is_held = true
    _grab_offset = global_position - get_global_mouse_position()  # preserve click offset
    z_index = Z_HELD
    DragController.set_held_document(self)

func _end_drag() -> void:
    _is_held = false
    z_index = Z_RESTING
    DragController.release_document(self)
```

### `DragController.gd` (Node in Desk scene, not an autoload)

```gdscript
# res://src/desk/DragController.gd
extends Node

var held_document: Node = null
var all_documents: Array[Node] = []

func register_document(doc: Node) -> void:
    all_documents.append(doc)

func set_held_document(doc: Node) -> void:
    held_document = doc
    var others = all_documents.filter(func(d): return d != doc)
    for i in others.size(): others[i].z_index = i
    doc.z_index = 100

func release_document(doc: Node) -> void:
    if held_document == doc: held_document = null
    for target in get_tree().get_nodes_in_group("drop_target"):
        if target is Area2D and doc in target.get_overlapping_areas():
            target.document_dropped(doc)
            return
```

### Shredder.tscn (drop zone test)

Root: **Area2D**, add to group `"drop_target"`. Add `CollisionShape2D` with `RectangleShape2D`.

```gdscript
# res://src/desk/Shredder.gd
extends Area2D
func _ready() -> void: add_to_group("drop_target")
func document_dropped(doc: Node) -> void:
    AudioManager.play("shredder")
    if doc.tip_data: EventBus.tip_shredded.emit(doc.tip_data)
    doc.queue_free()
```

### Desk.tscn

```
Desk (Node2D)               ← Desk.gd
├── Background (Sprite2D)   ← brown placeholder rectangle
├── DragControllerNode (Node)  ← DragController.gd
├── Documents (Node2D)
│   └── Document (instance of Document.tscn)
├── DropTargets (Node2D)
│   └── Shredder (instance of Shredder.tscn)
└── HUD (CanvasLayer)
    └── FocusLabel (Label)  ← "Focus: 12"
```

```gdscript
# res://src/desk/Desk.gd
extends Node2D
@onready var drag_controller = $DragControllerNode
@onready var documents_parent = $Documents
func _ready() -> void:
    for doc in documents_parent.get_children():
        drag_controller.register_document(doc)
    EventBus.focus_spent.connect(func(_a, remaining): $HUD/FocusLabel.text = "FOCUS: " + str(remaining))
```

### M1 Done When
- Document follows cursor; grab point stays where you clicked (no center-snap)
- Top document picks up correctly when stacked
- Shredder removes document when released over it
- No physics glitches

---

## M2 — Verification Phase (1.5–2 weeks)

### Document scene expanded

Add faces to the Document scene:

```
Document (Area2D)
├── FaceNormal (Sprite2D)    ← default
├── FaceUV (Sprite2D)        ← visible = false; revealed by UV lamp
├── CollisionShape2D
└── HighlightRect (ColorRect)
```

Add to `Document.gd`:

```gdscript
enum Face { NORMAL, UV_REVEALED }
var _current_face: Face = Face.NORMAL
@onready var face_normal: Sprite2D = $FaceNormal
@onready var face_uv: Sprite2D     = $FaceUV

func show_face(f: Face) -> void:
    _current_face = f
    face_normal.visible = (f == Face.NORMAL)
    face_uv.visible     = (f == Face.UV_REVEALED)

func on_tool_overlap(tool_name: String) -> void:
    if not DayManager.spend_focus(1): return
    match tool_name:
        "uv_lamp":
            show_face(Face.UV_REVEALED)
            EventBus.uv_lamp_activated.emit(self)
        "magnifier":
            show_face(Face.UV_REVEALED)  # or a zoomed face
            EventBus.magnifier_activated.emit(self)

func on_tool_leave(_tool: String) -> void:
    show_face(Face.NORMAL)
```

### Rulebook.tscn

```
Rulebook (Control)            ← anchored right edge; Rulebook.gd
├── Panel
│   ├── Title (Label)
│   ├── ScrollContainer
│   │   └── RuleList (VBoxContainer)   ← rules added dynamically
│   └── CloseButton (Button)
```

```gdscript
# res://src/desk/Rulebook.gd
extends Control
@onready var rule_list: VBoxContainer = $Panel/ScrollContainer/RuleList
const CLOSED_X = 1920.0; const OPEN_X = 1400.0
var _is_open = false

func _ready() -> void:
    position.x = CLOSED_X
    _load_rules_for_day(GameState.day_number)

func toggle() -> void:
    _is_open = not _is_open
    var tween = create_tween()
    tween.tween_property(self, "position:x", OPEN_X if _is_open else CLOSED_X, 0.3).set_ease(Tween.EASE_OUT)

func _load_rules_for_day(_day: int) -> void:
    for child in rule_list.get_children(): child.queue_free()
    # M2: hardcoded; M4: load from RuleRes .tres files
    for rule in [
        {"id": "TICKER_EXACT", "text": "The ticker on the fax must match the Registry exactly."},
        {"id": "FRESH_2D",     "text": "Shred tips issued more than 2 trading days before today."},
        {"id": "SIGNATURE",    "text": "Executive signature must match the Signature Card on file."}]:
        var lbl = RichTextLabel.new()
        lbl.bbcode_enabled = true; lbl.fit_content = true
        lbl.custom_minimum_size = Vector2(480.0, 0.0)
        lbl.text = "[b]" + rule["id"] + "[/b]\n" + rule["text"]
        rule_list.add_child(lbl)
        rule_list.add_child(HSeparator.new())
```

### RegistryTerminal.tscn

```
RegistryTerminal (Control)
├── Background (ColorRect)    ← dark green
├── Title (Label)             ← "EXCHANGE REGISTRY v2.1"
├── InputRow (HBoxContainer)
│   ├── PromptLabel (Label)   ← "> TICKER:"
│   └── TickerInput (LineEdit)
├── ResultPanel (VBoxContainer)
│   ├── CompanyNameLabel (Label)
│   ├── TickerLabel (Label)
│   └── SectorLabel (Label)
└── StatusLabel (Label)
```

```gdscript
# res://src/desk/RegistryTerminal.gd
extends Control
# M2: hardcoded dict; M4: load from CompanyRes .tres files
const REGISTRY = {
    "MICRO": {"display_name": "Microa Therapeutics", "sector": "BIO"},
    "VNTX":  {"display_name": "Vantex Capital Group", "sector": "MID"}
}
@onready var ticker_input: LineEdit = $InputRow/TickerInput
@onready var company_label: Label   = $ResultPanel/CompanyNameLabel
@onready var status_label: Label    = $StatusLabel

func _ready() -> void:
    ticker_input.text_submitted.connect(_on_lookup)

func _on_lookup(text: String) -> void:
    if not DayManager.spend_focus(1): return
    var ticker = text.strip_edges().to_upper()
    if ticker in REGISTRY:
        company_label.text = REGISTRY[ticker]["display_name"]
        status_label.text = "RECORD RETRIEVED"
    else:
        company_label.text = ""
        status_label.text = "NOT FOUND"
    ticker_input.text = ""
```

### Tool_Magnifier.tscn and Tool_UVLamp.tscn

Both use same drag pattern as Document but are tools (not tips). Add to group `"desk_tool"`.

```
MagnifierTool (Area2D)        ← Tool_Magnifier.gd; group: "desk_tool"
├── Sprite2D                  ← magnifier circle art
└── CollisionShape2D          ← CircleShape2D, radius 60
```

```gdscript
# res://src/desk/Tool_Magnifier.gd
extends Area2D
var _is_held = false; var _grab_offset = Vector2.ZERO

func _input_event(_viewport, event: InputEvent, _shape_idx: int) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        _is_held = event.pressed
        if _is_held: _grab_offset = global_position - get_global_mouse_position()

func _process(_delta: float) -> void:
    if _is_held:
        global_position = get_global_mouse_position() + _grab_offset
        for area in get_overlapping_areas():
            if area.is_in_group("document") and area.has_method("on_tool_overlap"):
                area.on_tool_overlap("magnifier")
```

### SignatureOverlay.tscn

```
SignatureOverlay (Control)     ← full-screen; visible = false
├── MemoSignatureRect (TextureRect)
├── CardSignatureRect (TextureRect)   ← draggable
└── InstructionLabel (Label)
```

```gdscript
# res://src/desk/SignatureOverlay.gd
extends Control
@onready var card_rect: TextureRect = $CardSignatureRect
var _dragging = false; var _offset = Vector2.ZERO

func activate(tip: Resource) -> void:
    if not DayManager.spend_focus(2): return
    if tip and tip.executive: card_rect.texture = tip.executive.signature_image
    visible = true
    EventBus.signature_overlay_activated.emit(tip)

func _input(event: InputEvent) -> void:
    if not visible: return
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        _dragging = event.pressed and card_rect.get_global_rect().has_point(event.position)
        if _dragging: _offset = card_rect.global_position - event.position
    if event is InputEventMouseMotion and _dragging:
        card_rect.global_position = event.position + _offset
    if event is InputEventKey and event.keycode == KEY_ENTER and event.pressed:
        visible = false
```

### Validator.gd (static helper, no scene)

```gdscript
# res://src/desk/Validator.gd
extends RefCounted

static func check(tip: Resource, player_action: String) -> Dictionary:
    var is_forged = tip.discrepancies.size() > 0 or tip.is_sting
    var result = {"action": player_action, "tip": tip, "correct": false, "outcome": ""}
    if player_action == "APPROVE":
        if not is_forged:        result.correct = true; result.outcome = "LEGIT_APPROVED"
        elif tip.is_sting:       result.outcome = "STING_APPROVED"
        else:                    result.outcome = "FORGERY_APPROVED"
    elif player_action == "SHRED":
        if is_forged:            result.correct = true; result.outcome = "FORGERY_SHREDDED"
        else:                    result.outcome = "LEGIT_SHREDDED"
    return result
```

**DocumentSlot** (drop zone that approves tips) handles verdict:

```gdscript
# res://src/desk/DocumentSlot.gd
extends Area2D
func _ready() -> void: add_to_group("drop_target")
func document_dropped(doc: Node) -> void:
    if not doc.tip_data: return
    if not DayManager.spend_focus(1): return
    var verdict = Validator.check(doc.tip_data, "APPROVE")
    match verdict.outcome:
        "LEGIT_APPROVED":
            GameState.approve_ticker(doc.tip_data.company.ticker)
            EventBus.tip_approved.emit(doc.tip_data)
        "STING_APPROVED":
            HeatSystem.add_heat("sting_triggered")
            EventBus.tip_approved.emit(doc.tip_data)
        "FORGERY_APPROVED":
            EventBus.tip_approved.emit(doc.tip_data)
        "LEGIT_SHREDDED":
            GameState.broker_trust -= 5.0
    doc.queue_free()
```

### Five Discrepancy IDs

Used in `TipRes.discrepancies` array and caught by Rulebook rules:

```
TICKER_SPOOF           — ticker on fax doesn't match Registry (e.g., "M1CRO" vs "MICRO")
STALE_DATE             — issued_day is more than 2 days before today
SIGNATURE_MISMATCH     — executive signature curves don't match card on file
MISSING_UV             — BIO-sector tips require UV watermark; this one lacks it
INTERNAL_CONTRADICTION — price target contradicts the direction stated
```

### M2 Done When
- Dragging magnifier over document reveals spoofed ticker on FaceUV
- Rulebook slides in/out and lists 3 rules
- Registry returns correct company for valid ticker; "NOT FOUND" for invalid
- APPROVE on clean tip → ticker unlocked; on sting → heat spikes 30
- SHRED on forged tip → correct outcome logged
- Focus counts down; exhaustion auto-transitions to TERMINAL

---

## M3 — Vertical Slice (2.5–3.5 weeks)

### Terminal.tscn with SubViewport + CRT Shader

```
Terminal (Node)
├── MonitorSprite2D (Sprite2D)           ← CRT shader on Material; ViewportTexture pointing at TerminalViewport
├── TerminalViewport (SubViewport)
│   └── TerminalUI (Control)            ← TradeScreen.gd
│       ├── TopBar (HBoxContainer)
│       │   ├── DayLabel (Label)
│       │   └── BalanceLabel (Label)
│       ├── InsiderPanel (VBoxContainer)
│       │   ├── TickerList (VBoxContainer)
│       │   ├── LeverageSlider (instance)
│       │   └── ExecuteButton (Button)
│       ├── PublicMarketPanel (VBoxContainer)
│       │   └── ChartView (instance)
│       └── ConfidenceBar (ProgressBar)
└── ResolutionFX (Node)                  ← ResolutionFX.gd
    ├── ChartLine (Line2D)
    ├── ResultLabel (Label)
    └── ScreenFlash (ColorRect)
```

**Wiring SubViewport to Sprite2D:**
1. Select `MonitorSprite2D` → Inspector → **Material** → New ShaderMaterial → assign `res://src/fx/crt.gdshader`
2. Under the shader's uniforms: **screen_texture** → New ViewportTexture → select `TerminalViewport`

### CRT Shader

```glsl
// res://src/fx/crt.gdshader
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float scanline_intensity : hint_range(0.0, 1.0) = 0.3;
uniform float barrel_strength    : hint_range(0.0, 1.0) = 0.15;
uniform float vignette_strength  : hint_range(0.0, 2.0) = 0.6;
uniform float time_uniform = 0.0;

void fragment() {
    vec2 uv = UV;
    vec2 center = uv - 0.5;
    float dist = dot(center, center);
    uv = uv + center * dist * barrel_strength;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        COLOR = vec4(0.0, 0.0, 0.0, 1.0); return;
    }
    vec4 col = texture(screen_texture, uv);
    float scan = sin(uv.y * 1080.0 * 3.14159) * 0.5 + 0.5;
    col.rgb *= 1.0 - (scanline_intensity * (1.0 - scan));
    float vignette = 1.0 - dot(center * 1.5, center * 1.5);
    col.rgb *= mix(1.0, vignette, vignette_strength);
    col.rgb *= 1.0 - 0.02 * sin(time_uniform * 8.0);
    COLOR = col;
}
```

Drive `time_uniform` from GDScript each frame: `mat.set_shader_parameter("time_uniform", Time.get_ticks_msec() / 1000.0)`

### TradeScreen.gd

```gdscript
# res://src/terminal/TradeScreen.gd
extends Control
var selected_ticker = ""; var order_type = "LONG"
var position_size = 1000.0; var leverage = 1.0

@onready var confidence_bar: ProgressBar = $TerminalUI/ConfidenceBar
@onready var execute_button: Button      = $TerminalUI/InsiderPanel/ExecuteButton
@onready var balance_label: Label        = $TerminalUI/TopBar/BalanceLabel

func _ready() -> void:
    EventBus.phase_changed.connect(func(p): visible = (p == DayManager.PHASE_TERMINAL))
    EventBus.ticker_unlocked.connect(func(t): selected_ticker = t; _refresh_ui())
    EventBus.balance_changed.connect(func(b): balance_label.text = "$" + str(snapped(b, 0.01)))
    execute_button.pressed.connect(_on_execute)

func set_order_type(type: String) -> void: order_type = type
func set_leverage(value: float) -> void: leverage = clamp(value, 1.0, 5.0)

func _on_execute() -> void:
    if selected_ticker == "": return
    var result = _resolve_trade(0.75)  # confidence hardcoded in M3; from Validator in M4
    EventBus.trade_executed.emit(result)
    $"../ResolutionFX".play(result)

func _resolve_trade(confidence: float) -> Dictionary:
    var rng = RandomNumberGenerator.new()
    rng.seed = GameState.day_number * 1000 + GameState.approved_tickers.size()
    var mean     = 0.15 * confidence * (1.0 if order_type == "LONG" else -1.0)
    var variance = 0.25 * (1.0 - confidence) + 0.05
    var u1 = max(rng.randf(), 0.0001); var u2 = rng.randf()
    var normal = sqrt(-2.0 * log(u1)) * cos(2.0 * PI * u2)
    var pct = mean + variance * normal
    if rng.randf() < 0.10: pct = -abs(pct)   # 10% bad intel chance
    return {"ticker": selected_ticker, "order_type": order_type,
            "position": position_size, "leverage": leverage,
            "pl": position_size * leverage * pct, "is_insider": true, "perfect_timing": true}

func _refresh_ui() -> void:
    confidence_bar.value = 75.0
```

### LeverageSlider.tscn

```
LeverageSlider (VBoxContainer)    ← LeverageSlider.gd
├── SliderLabel (Label)
├── HSlider                       ← min=1.0, max=5.0, step=0.5
└── WarningLabel (Label)
```

```gdscript
# res://src/terminal/LeverageSlider.gd
extends VBoxContainer
signal leverage_changed(value: float)
@onready var slider: HSlider     = $HSlider
@onready var lbl: Label          = $SliderLabel
@onready var warn: Label         = $WarningLabel
func _ready() -> void: slider.value_changed.connect(_on_change)
func _on_change(v: float) -> void:
    lbl.text = "LEVERAGE: " + str(v) + "x"
    if v >= 3.0:   warn.text = "MAXIMUM RISK";      warn.modulate = Color(1, 0.2, 0.2)
    elif v >= 2.0: warn.text = "MARGIN TERRITORY";  warn.modulate = Color(1, 0.85, 0)
    else:          warn.text = ""
    leverage_changed.emit(v)
```

### ResolutionFX.gd (slot-machine animation)

```gdscript
# res://src/terminal/ResolutionFX.gd
extends Node
@onready var chart_line: Line2D    = $ChartLine
@onready var result_label: Label   = $ResultLabel
@onready var screen_flash: ColorRect = $ScreenFlash

func play(result: Dictionary) -> void:
    _thrash_chart()
    await get_tree().create_timer(0.3).timeout
    await _ratchet()
    _reveal(result)

func _thrash_chart() -> void:
    var t = create_tween().set_loops(6)
    t.tween_property(chart_line, "position:y", -20.0, 0.05)
    t.tween_property(chart_line, "position:y",  20.0, 0.05)

func _ratchet() -> Signal:
    for d in [0.05, 0.05, 0.07, 0.10, 0.14, 0.18, 0.22, 0.28]:
        AudioManager.play("ratchet_click")
        await get_tree().create_timer(d).timeout
    return get_tree().create_timer(0.0).timeout

func _reveal(result: Dictionary) -> void:
    var pl = result.get("pl", 0.0); var win = pl > 0.0
    result_label.text = ("+" if win else "") + "$" + str(snapped(pl, 0.01))
    result_label.modulate = Color(0.2, 1.0, 0.2) if win else Color(1.0, 0.2, 0.2)
    result_label.visible = true
    screen_flash.color = Color(0, 1, 0, 0.4) if win else Color(1, 0, 0, 0.4)
    screen_flash.visible = true
    var tween = create_tween()
    tween.tween_property(screen_flash, "color:a", 0.0, 0.5)
    tween.finished.connect(func(): screen_flash.visible = false)
    AudioManager.play("win_chime" if win else "loss_siren")
```

### ChartView.gd (candlestick chart via `_draw()`)

```gdscript
# res://src/terminal/ChartView.gd
extends Control
var _prices: Array[float] = []
const CW = 8.0; const CM = 2.0

func load_ticker(ticker: String) -> void:
    _prices = MarketSim.get_prices(ticker, 30); queue_redraw()

func _draw() -> void:
    if _prices.is_empty(): return
    var w = size.x; var h = size.y
    var mn = _prices.min(); var mx = _prices.max()
    var rng = max(mx - mn, 0.001)
    for i in _prices.size() - 1:
        var o = _prices[i]; var c = _prices[i + 1]
        var x = i * (CW + CM)
        var oy = h - ((o - mn) / rng) * h
        var cy = h - ((c - mn) / rng) * h
        var color = Color(0.2, 0.9, 0.2) if c >= o else Color(0.9, 0.2, 0.2)
        draw_rect(Rect2(x, min(oy, cy), CW, max(abs(cy - oy), 2.0)), color)
```

### Ledger.tscn

```
Invoice (Control)             ← Ledger.gd
├── Background (TextureRect)
├── Header (Label)
├── LineItemList (VBoxContainer)
├── TotalLabel (Label)
├── BalanceLabel (Label)
├── DebtLabel (Label)
└── PayButton (Button)
```

```gdscript
# res://src/ledger/Ledger.gd
extends Control
@onready var list: VBoxContainer = $LineItemList
@onready var total_lbl: Label    = $TotalLabel
@onready var balance_lbl: Label  = $BalanceLabel
@onready var debt_lbl: Label     = $DebtLabel
@onready var pay_btn: Button     = $PayButton
var _items: Array = []

func _ready() -> void:
    EventBus.phase_changed.connect(func(p):
        visible = (p == DayManager.PHASE_LEDGER)
        if visible: _build())
    pay_btn.pressed.connect(_on_pay)

func _build() -> void:
    for c in list.get_children(): c.queue_free()
    _items = Economy.build_invoice(GameState.day_number)
    var total = 0.0
    for item in _items:
        var row = HBoxContainer.new()
        var lbl = Label.new(); lbl.text = item["label"]
        var amt = Label.new(); amt.text = "$" + str(snapped(abs(item["amount"]), 0.01))
        amt.modulate = Color(1, 0.3, 0.3)
        row.add_child(lbl); row.add_child(amt); list.add_child(row)
        total += item["amount"]
    total_lbl.text   = "TOTAL DUE: $" + str(snapped(abs(total), 0.01))
    balance_lbl.text = "AVAILABLE: $" + str(snapped(GameState.balance, 0.01))
    debt_lbl.text    = "REMAINING DEBT: $" + str(snapped(GameState.debt, 0.01))

func _on_pay() -> void:
    if not Economy.settle_invoice(_items):
        var t = create_tween().set_loops(3)
        t.tween_property(total_lbl, "modulate", Color(1,0,0), 0.1)
        t.tween_property(total_lbl, "modulate", Color(1,1,1), 0.1)
```

### HeatMeter.tscn and DebtClock.tscn

```gdscript
# res://src/ui/HeatMeter.gd
extends Control
@onready var bar: ColorRect = $MercuryBar
@onready var lbl: Label     = $BandLabel
const BAR_H = 200.0
func _ready() -> void:
    EventBus.heat_changed.connect(func(v):
        var t = v / 100.0
        bar.size.y = BAR_H * t; bar.color = Color(t, 1.0-t, 0))
    EventBus.heat_band_changed.connect(func(b): lbl.text = b)

# res://src/ui/DebtClock.gd
extends Control
@onready var owed: Label = $OwedLabel
@onready var days: Label = $DaysLabel
func _ready() -> void:
    EventBus.debt_changed.connect(func(_v): _refresh())
    EventBus.day_advanced.connect(func(_n): _refresh())
    _refresh()
func _refresh() -> void:
    owed.text = "OWED: $" + str(snapped(GameState.debt, 1.0))
    var left = 30 - GameState.day_number
    days.text = "DAYS LEFT: " + str(max(0, left))
    modulate = Color(1, 0.2, 0.2) if left <= 5 else Color(1,1,1)
```

### Main.tscn — Root Scene, Phase Router

```
Main (Node)              ← Main.gd
├── DeskScene            ← instance of Desk.tscn
├── TerminalScene        ← instance of Terminal.tscn
├── LedgerScene          ← instance of Invoice.tscn
├── PhoneScene           ← instance of BurnerPhone.tscn
├── EndingScreen         ← instance of EndingScreen.tscn
└── HUD (CanvasLayer)
    ├── HeatMeter (instance)
    └── DebtClock (instance)
```

```gdscript
# res://src/ui/Main.gd
extends Node
@onready var scenes = {
    "INBOX":    $DeskScene,    "TERMINAL":  $TerminalScene,
    "LEDGER":   $LedgerScene,  "PHONE":     $PhoneScene,
}
@onready var ending: Control = $EndingScreen

func _ready() -> void:
    EventBus.phase_changed.connect(_on_phase)
    DayManager.start_day()

func _on_phase(phase: String) -> void:
    for s in scenes.values(): s.visible = false
    ending.visible = false
    if phase in scenes: scenes[phase].visible = true
    elif phase.begins_with("ENDING"): ending.visible = true; ending.show_ending(phase)
```

Evening stub:

```gdscript
# res://src/phone/BurnerPhone.gd
extends Control
func _ready() -> void:
    EventBus.phase_changed.connect(func(p): visible = (p == DayManager.PHASE_PHONE))
    $AdvanceButton.pressed.connect(func(): SaveManager.save(); DayManager.advance_day())
```

### M3 Done When
- Full day: desk → approve → terminal → execute → P&L animation → ledger → pay → advance day
- Slot-machine thrash → ratchet clicks → result reveal works
- Ledger shows correct rent + fees
- Heat meter changes after trade
- Debt clock shows correct values and turns red < 5 days
- Fail 1: set `HeatSystem.heat = 99` → place trade → Raid ending appears
- Fail 2: negative balance → Margin Called ending appears
- Phase-1 clock forces TERMINAL when it hits zero

---

## Data Resource Schemas {#data}

Create these in `res://src/resources/`. The `class_name` declaration lets Godot show them in **Inspector → New Resource**.

```gdscript
# res://src/resources/CompanyRes.gd
class_name CompanyRes
extends Resource
@export var display_name: String = ""
@export var ticker: String = ""
@export var logo: Texture2D = null
@export var sector: String = ""          # "BIO", "MID", "MACRO"
@export var registry_address: String = ""
@export var founded_year: int = 1990
```

```gdscript
# res://src/resources/ExecutiveRes.gd
class_name ExecutiveRes
extends Resource
@export var exec_name: String = ""
@export var title: String = ""
@export var company: CompanyRes = null
@export var signature_image: Texture2D = null
@export var resigned_on_day: int = -1    # -1 = still employed
```

```gdscript
# res://src/resources/TipRes.gd
class_name TipRes
extends Resource
@export var company: CompanyRes = null
@export var executive: ExecutiveRes = null
@export var direction: int = 1           # +1 = long, -1 = short
@export var event_text: String = ""
@export var issued_day: int = 1
@export var maturity_day: int = 1
@export var window_days: int = 1
@export var chain_id: String = ""        # "" = standalone tip
@export var chain_part: int = 0
@export var chain_total: int = 1
@export var discrepancies: Array[String] = []  # empty = clean
@export var is_sting: bool = false
@export var informant: Resource = null
@export var true_confidence: float = 1.0
```

```gdscript
# res://src/resources/RuleRes.gd
class_name RuleRes
extends Resource
@export var rule_id: String = ""
@export var unlock_day: int = 1
@export var sector_filter: String = ""   # "" = all sectors
@export var rulebook_text: String = ""
@export var discrepancy_type: String = ""  # which DISCREPANCY_* this catches
@export var is_active: bool = true
```

```gdscript
# res://src/resources/UpgradeRes.gd
class_name UpgradeRes
extends Resource
enum Category { DESK, INFORMANT, MARKET, SECURITY }
@export var upgrade_id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var category: Category = Category.DESK
@export var cost: float = 0.0
@export var recurring_fee: float = 0.0
@export var trust_gate: float = 0.0
@export var unlock_day: int = 1
@export var effect_hooks: Array[Dictionary] = []
```

To create a `.tres` instance: In the FileSystem dock right-click a `data/` folder → **New Resource** → select the class name → fill fields in the Inspector → save as e.g. `data/companies/microa_therapeutics.tres`.

---

## Scene Graph (Every .tscn for M0–M3)

| Scene File | Root Type | Phase | Purpose |
|---|---|---|---|
| `res://src/ui/Main.tscn` | `Node` | All | Phase router; root scene |
| `res://src/desk/Desk.tscn` | `Node2D` | 1 | Physical desk; parents all documents and tools |
| `res://src/desk/Document.tscn` | `Area2D` | 1 | Reusable draggable fax/memo/fragment |
| `res://src/desk/Shredder.tscn` | `Area2D` | 1 | Drop target; destroys doc, emits `tip_shredded` |
| `res://src/desk/DocumentSlot.tscn` | `Area2D` | 1 | Drop target; approves tip, unlocks ticker |
| `res://src/desk/Rulebook.tscn` | `Control` | 1 | Sliding binder listing active rules |
| `res://src/desk/RegistryTerminal.tscn` | `Control` | 1 | Ticker lookup database |
| `res://src/desk/Tool_Magnifier.tscn` | `Area2D` | 1 | Draggable; reveals fine print |
| `res://src/desk/Tool_UVLamp.tscn` | `Area2D` | 1 | Draggable; reveals UV watermarks |
| `res://src/desk/SignatureOverlay.tscn` | `Control` | 1 | Full-screen signature comparison |
| `res://src/desk/DeskClock.tscn` | `Control` | 1 | Phase-1 countdown display |
| `res://src/terminal/Terminal.tscn` | `Node` | 2 | SubViewport + CRT Sprite2D wrapper |
| `res://src/terminal/LeverageSlider.tscn` | `VBoxContainer` | 2 | Leverage control with warnings |
| `res://src/terminal/ChartView.tscn` | `Control` | 2 | Candlestick chart via `_draw()` |
| `res://src/ledger/Invoice.tscn` | `Control` | 3 | Receipt with dynamic line items + PAY |
| `res://src/phone/BurnerPhone.tscn` | `Control` | Eve | Broker stub + Advance Day button |
| `res://src/ui/HeatMeter.tscn` | `Control` | HUD | Diegetic thermometer |
| `res://src/ui/DebtClock.tscn` | `Control` | HUD | Debt readout, turns red near deadline |
| `res://src/ui/EndingScreen.tscn` | `Control` | End | Raid / Margin Called / Terminated |
| `res://src/ui/MainMenu.tscn` | `Control` | Meta | New Game / Continue / Quit |

---

## Verification Checklist

### M0
1. Open Godot → project loads, Output panel has no errors
2. Temporary test scene: print `GameState.balance` → outputs `25000`
3. GUT → Run All → 3/3 pass

### M1
1. Run `Desk.tscn`; drag document — grab point stays where you clicked
2. Stack two documents; pick up top one — correct document is grabbed
3. Drop onto Shredder → document disappears
4. Drop elsewhere → document stays

### M2
1. Drag magnifier over document with `discrepancies = ["TICKER_SPOOF"]` → FaceUV shows
2. Rulebook toggle → 3 rules visible
3. Registry: type "MICRO" → shows "Microa Therapeutics"
4. GUT tests for Validator: sting approved returns `STING_APPROVED`; legit shredded returns `correct = false`
5. APPROVE clean tip → `EventBus.tip_approved` fires; APPROVE sting → heat +30
6. Focus reaches 0 → phase auto-transitions to TERMINAL

### M3 (scripted walkthrough)
1. Start `Main.tscn`; verify one tip; approve it → TERMINAL opens
2. Approved ticker appears in terminal list
3. Lever at 2x → yellow "MARGIN TERRITORY" label
4. EXECUTE → chart twitches → ratchet clicks → P&L reveals in correct color
5. `GameState.balance` changed by correct P&L amount
6. LEDGER shows `$1,200` rent + `$800` terminal fee
7. SETTLE → balance decreases; PHONE appears
8. Advance Day → `day_number` is 2; heat increased
9. Fail test: `HeatSystem.heat = 99` → trade → Raid ending screen
10. GUT: seeded `_resolve_trade(0.75)` called twice with same day → same `pl`