# STOCKS, PLEASE — Project Guide (for learning Godot)

This is a map of the codebase written for someone new to Godot. It explains **what each
folder and file does**, the **handful of Godot concepts** the project is built on (each
tied to a real file here so you can read a working example), and **where to learn more**.

If you read three things first, make it these:
1. This guide (the map).
2. `GDD.md` — what the game *is* (design).
3. `GODOT_PLAN.md` — the milestone roadmap (M0→M7) to a full game.

---

## 1. How to open and run it

1. Install **Godot 4.7** (the plain GDScript build, not the .NET/C# one) from <https://godotengine.org/download>.
2. Open the editor → **Import** → pick `project.godot` in this folder.
3. Press **F5** (or the ▶ Play button). The game starts at `src/ui/Main.tscn`.
4. To run the tests: open `tests/TestRunner.tscn` and press **F6** (Run Current Scene); read the **Output** panel (see §6).

**One day of play:** verify the fax tips on the desk → drag good ones to **APPROVE SLOT**
and forgeries to the **SHREDDER** → **GO TO MARKET** → set leverage, **EXECUTE** a trade →
**CLOSE MARKET** → **SETTLE** the invoice → **ADVANCE DAY**.

> New to the editor itself? Do the official [Step by step](https://docs.godotengine.org/en/stable/getting_started/step_by_step/index.html)
> guide and [Your first 2D game](https://docs.godotengine.org/en/stable/getting_started/first_2d_game/index.html) once — a couple of hours that will make everything below click.

---

## 2. The big picture (architecture in one paragraph)

The game is a stack of **scenes** (the things you see) sitting on top of a set of
always-on **autoload singletons** (the game's brain and memory). Scenes never call each
other directly — they shout into a shared **EventBus** of signals, and whoever cares
listens. All *content* (companies, tips, rules) lives in **data files** (`.tres`), not in
code, so you add a new tip by adding a file, not by editing scripts.

```
        autoloads (always loaded, hold all state)
   EventBus  GameState  HeatSystem  Economy  DayManager  MarketSim ...
        ▲  signals in/out          ▲ read & write state
        │                          │
   ┌────┴──────────────────────────┴───────────────────────────┐
   │  Desk (verify)  →  Terminal (trade)  →  Ledger (pay)  →  Phone  │
   └──────────────── DayManager drives this phase order ───────────┘
```

---

## 3. Folder layout

```
stocks-please/
├─ project.godot        ← engine config: window size, the 8 autoloads, main scene
├─ GDD.md               ← game design document (the vision)
├─ GODOT_PLAN.md        ← milestone roadmap M0→M7
├─ PROJECT_GUIDE.md     ← you are here
│
├─ addons/             ← (reserved for editor plugins; empty for now)
│
├─ data/                ← CONTENT as .tres resource files (no code)
│  ├─ companies/        ← microa.tres, vantex.tres  (name, ticker, sector)
│  ├─ executives/       ← halloran.tres            (who "signs" a memo)
│  └─ tips/             ← tip_clean / tip_spoof / tip_sting  (the fax packets)
│
├─ src/                 ← ALL the code and scenes, grouped by game area
│  ├─ autoload/         ← the singletons (the brain) — see §4
│  ├─ resources/        ← the *shapes* of the data (schemas) — see §5
│  ├─ desk/             ← Phase 1: documents, drag, tools, rulebook, registry
│  ├─ terminal/         ← Phase 2: trade screen, leverage, resolution animation
│  ├─ ledger/           ← Phase 3: the daily invoice
│  ├─ phone/            ← Evening: advance the day, save
│  ├─ ui/               ← Main router, HUD (heat meter, debt clock), ending screen
│  └─ fx/               ← shaders (the CRT effect)
│
└─ tests/               ← dependency-free tests for the pure-logic systems
```

**Guiding principle:** *code is generic systems; `data/` is content.* That separation is
what makes 60 days of a game achievable solo — the systems are written once, and days are
assembled from data.

---

## 4. The autoloads — the game's brain (`src/autoload/`)

An **autoload** (a.k.a. *singleton*) is a node Godot loads once at startup and keeps alive
for the whole game. You reference it by name from anywhere (`GameState.balance`). They hold
state that must survive when scenes come and go.
📖 [Singletons (Autoload)](https://docs.godotengine.org/en/stable/tutorials/scripting/singletons_autoload.html)

| File | Role | Good first read because… |
|---|---|---|
| `EventBus.gd` | **Only signal declarations**, no logic. The project's nervous system. | Shows every event the game can broadcast in one place. |
| `GameState.gd` | The save-able truth: balance, debt, day, trust, owned upgrades. | Simple getters/setters; `reset()` shows how a new run starts. |
| `DayManager.gd` | The **state machine** that drives INBOX→TERMINAL→LEDGER→PHONE and the Focus budget. | This *is* the game loop. Start here to understand flow. |
| `Economy.gd` | Builds the daily invoice, applies trade profit/loss. | Pure functions you can unit-test (and `tests/` does). |
| `HeatSystem.gd` | The "how suspicious are you" meter, its bands, and the audit/raid triggers. | Clear example of data-driven tuning (`HEAT_SOURCES`). |
| `MarketSim.gd` | Public-market price history (the honest-trading path). | |
| `AudioManager.gd` / `SaveManager.gd` | Sound routing (stub for now) and JSON save/load. | `SaveManager` shows reading/writing `user://` files. |

The load **order matters** and is set in `project.godot` under `[autoload]`: `EventBus`
is first because everyone else connects to its signals in their `_ready()`.

---

## 5. Signals, scenes, nodes, and resources — the four core ideas

These four Godot concepts cover ~90% of the project. Each is shown by a real file here.

### Signals (events) — *how parts talk without knowing each other*
A signal is a message a node emits ("trade happened"); other nodes `connect` to it and
react. This is why the desk doesn't need a reference to the heat meter.
- **See it:** `EventBus.gd` declares `signal trade_executed(result)`. `TradeScreen.gd`
  does `EventBus.trade_executed.emit(result)`. `HeatSystem.gd` does
  `EventBus.trade_executed.connect(_on_trade_executed)`. Three files, one conversation.
- 📖 [Using signals](https://docs.godotengine.org/en/stable/getting_started/step_by_step/signals.html)

### Nodes & Scenes — *the building blocks*
A **node** is one object (a Label, a Button, an Area2D). A **scene** is a saved tree of
nodes (a `.tscn` file) that you can reuse and instance. A scene can contain other scenes.
- **See it:** `src/desk/Document.tscn` is one fax (an `Area2D` with a colored card, a
  collision shape, a label). `src/desk/Desk.tscn` *instances* `Document.tscn` three times.
- 📖 [Nodes and Scenes](https://docs.godotengine.org/en/stable/getting_started/step_by_step/nodes_and_scenes.html) · [Nodes and scene instances](https://docs.godotengine.org/en/stable/tutorials/scripting/nodes_and_scene_instances.html)

### Scripts (GDScript) — *the behavior attached to a node*
Each `.gd` file `extends` a node type and adds behavior. `_ready()` runs once when the
node enters the tree; `_process(delta)` runs every frame.
- **See it:** `src/desk/Document.gd` (`extends Area2D`) is the drag logic — `_begin_drag`
  stores a grab offset, `_process` follows the mouse. Short and very readable.
- 📖 [GDScript reference](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_basics.html) · [Style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html)

### Resources (`.tres`) — *data as files*
A **Resource** is a saved data object. We define its *shape* with a script that has a
`class_name` (in `src/resources/`), then create instances as `.tres` files (in `data/`).
- **See it:** `src/resources/TipRes.gd` defines the fields of a tip; `data/tips/tip_spoof.tres`
  is one filled-in tip (a forgery, flagged with `discrepancies = ["TICKER_SPOOF"]`).
  `Document.tscn` has a `tip_data` slot you point at one of these files.
- 📖 [Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html)

---

## 6. The areas of the game, file by file

### `src/desk/` — Phase 1: verification (the heart of the game)
- `Desk.gd` / `Desk.tscn` — the room: lays out documents, tools, drop targets, the HUD.
- `Document.gd` / `Document.tscn` — a draggable fax. Uses an `Area2D` so the mouse can
  "pick" it; we set its position to follow the cursor each frame (no physics).
- `DragController.gd` — the single drag arbiter: draggables forward mouse presses to
  it, it grabs only the topmost one under the cursor, and it handles release globally
  (so nothing sticks to the cursor). Also decides what a document was dropped on.
- `Shredder.gd` / `DocumentSlot.gd` — drop targets (destroy vs. approve a tip). Both
  run the Validator so every quadrant of the approve/shred outcome matrix applies.
- `DeskTool.gd` (used by `Tool_Magnifier.tscn` / `Tool_UVLamp.tscn`) — draggable
  inspection tools; overlapping a document reveals its hidden face (1 Focus, once).
- `Rulebook.gd` (press **TAB**) and `RegistryTerminal.gd` — the reference material you
  check tips against.
- `Validator.gd` — pure logic: given a tip and your APPROVE/SHRED choice, what's the
  outcome? This is the most test-worthy file in the folder.

### `src/terminal/` — Phase 2: trading
- `TradeScreen.gd` / `Terminal.tscn` — pick the unlocked ticker, set leverage, EXECUTE.
- `LeverageSlider.gd` — a reskinned slider that warns as you push into risky territory.
- `ResolutionFX.gd` — the slot-machine "ratchet then reveal" animation, built with
  **Tweens** (Godot's way to animate a property over time).
- `ChartView.gd` — draws a candlestick chart with `_draw()` (custom 2D drawing). *Not wired
  into a scene yet — a good first feature to add (see §8).*

### `src/ledger/` and `src/phone/`
- `Ledger.gd` / `Invoice.tscn` — builds the receipt from `Economy.build_invoice()` and
  settles it.
- `BurnerPhone.gd` — the evening screen: saves and calls `DayManager.advance_day()`.

### `src/ui/`
- `Main.gd` / `Main.tscn` — the **root scene**. It listens to `phase_changed` and shows/
  hides the right sub-scene. This is the spine that connects everything.
- `HeatMeter.gd`, `DebtClock.gd` — diegetic HUD that just listens to EventBus signals.
- `EndingScreen.gd` — shows Raid / Margin Called / Terminated and a restart button.

### `src/fx/` — shaders
- `crt.gdshader` — the old-monitor look (scanlines, curvature). A **shader** is a tiny
  program that runs on the GPU per-pixel. It's written, not yet attached to a scene
  (planned for the polish milestone, M6).
- 📖 [Introduction to shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/introduction_to_shaders.html)

---

## 7. Testing (`tests/`)

The project uses a **tiny, dependency-free test runner** (`tests/TestRunner.gd`) instead of
a third-party framework, so tests never break when you update Godot. It's a normal scene
that runs checks in `_ready()` and reports pass/fail.
- **Run in the editor:** open `tests/TestRunner.tscn` and press **F6** (Run Current Scene);
  read the **Output** panel.
- **Run headless** (for CI or the terminal): `godot --headless res://tests/TestRunner.tscn`
  — the process exit code equals the number of failed checks (0 = all passed).
- It currently checks the invoice math (`Economy`), the heat bands and audit trigger
  (`HeatSystem`), deterministic trade resolution (`TradeScreen`), discrepancy detection
  (`Validator`), the public-market no-edge/cold-heat path and PDT throttle (`MarketSim`),
  and verification confidence (`GameState`).

Logic that's a pure function of its inputs (`Economy`, `HeatSystem`, `Validator`) is the
easiest and most valuable thing to test — add a `_check(...)` whenever you touch those.

> Want a full-featured framework later? **GUT** ([docs](https://gut.readthedocs.io/) ·
> [GitHub](https://github.com/bitwes/Gut)) is the Godot standard. If you add it, install the
> GUT version that matches *your exact Godot version* — GUT's minor version tracks Godot's
> (e.g. GUT 9.7.x for Godot 4.7) — from the in-editor **AssetLib**. Mismatched versions fail
> to compile, which is exactly why this project keeps the built-in runner instead.

---

## 8. Where this is, and the road to a full game

**Right now** one Tier-1 day is fully playable (verify → trade → pay → advance, with two
fail endings). The systems exist; the *content pipeline* does not yet — so day 2 currently
shows an empty desk. `GODOT_PLAN.md` has the full milestone plan; the next concrete steps:

- **Make day 2+ work (Milestone M4):** write a `TipGenerator` that builds each day's tips
  from the `data/` resources, instead of the three hand-placed faxes. This is the single
  biggest unlock — it turns "one day" into "a game."
- **Good first exercises to learn the codebase** (small, self-contained):
  1. Add a new company and a new clean tip as `.tres` files — *no code needed*. Confirms
     you understand the data pipeline.
  2. Wire `ChartView.tscn` into the Terminal's public-market tab (drawing + a new scene).
  3. Re-introduce the `crt.gdshader` on the terminal via a SubViewport (shaders + viewports).
  4. Make the magnifier and UV lamp reveal *different* things (data + reveal logic).
- **Then:** Tiers 2–3, the upgrade shop, informants, and the remaining endings (M5),
  followed by art/audio polish (M6) and balancing/shipping (M7).

### A learning path that matches this project
1. [Step by step](https://docs.godotengine.org/en/stable/getting_started/step_by_step/index.html) → [Your first 2D game](https://docs.godotengine.org/en/stable/getting_started/first_2d_game/index.html) (editor + nodes + signals fundamentals).
2. [Signals](https://docs.godotengine.org/en/stable/getting_started/step_by_step/signals.html) and [Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html) (the two ideas this codebase leans on hardest).
3. [GDScript reference](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_basics.html) as a lookup whenever syntax is unclear.
4. The full [Godot 4 manual](https://docs.godotengine.org/en/stable/) for everything else.

> Tip: the fastest way to learn here is to open one autoload (start with `DayManager.gd`),
> read it top to bottom, then follow one signal it emits to the scene that reacts. Do that
> three times and the whole architecture will feel familiar.
