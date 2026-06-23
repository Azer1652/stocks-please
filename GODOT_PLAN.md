# STOCKS, PLEASE — Godot Implementation Plan

> Companion to `GDD.md`. How to build the game described there in **Godot 4**, from empty repo to shippable build.
> Scope-honest: this is a large game. The plan front-loads a **thin vertical slice** (one playable Tier‑1 day) and only then scales content via a data-driven generator.

---

## 0. Decisions Up Front

| Decision | Choice | Rationale |
|---|---|---|
| **Engine** | **Godot 4.7** (4.4 minimum) | Current stable; needed for modern 2D, `Resource` workflow, shaders. |
| **Language** | **GDScript** | The whole game is data + UI + light math; GDScript keeps iteration fast and matches the reference dragging repo. No C# needed (revisit only if a perf hotspot appears — unlikely for a desk game). |
| **Renderer** | **Forward+ or Mobile** | 2D-only; Mobile renderer is lighter and fine. Use Forward+ if the CRT/post shaders want it. |
| **Dimension** | **2D** (`Node2D`/`Control` hybrid) | Diegetic desk = 2D scene. Physical objects (documents, tools) = `Node2D` with areas; programs/menus (terminal, registry) = `Control` UI. |
| **Resolution** | 1920×1080 design, `canvas_items` stretch, `expand` aspect | Desktop-first; scales cleanly. |
| **Save format** | JSON via `FileAccess` + `JSON` (human-debuggable) or `ResourceSaver` for typed saves | Start with JSON for transparency during dev. |
| **Source control** | git (init this repo), `.gitignore` for `.godot/`, `export_presets` secrets | Repo currently only has design docs. |

### Reference assets (from `concept.md`)
- **`Godot-Document-Dragging`** (github.com/erdavids/Godot-Document-Dragging): the click-drag paper technique — papers as draggable bodies, a `PaperGetter` area to pick the topmost overlapping paper by z-index. **Caveat:** it targets **Godot 3** (`KinematicBody2D`). In Godot 4 that node is `CharacterBody2D`; for cursor-driven dragging we don't need physics integration at all — port to **`Area2D` + manual position follow** (see §5). Use the repo for the *z-index/topmost-pick logic*, not its node types verbatim.
- **Asset 5050 = "Godot AI"** (MCP editor bridge): optional dev accelerator that lets an AI assistant build scenes/scripts/shaders inside the editor. Optional, not a runtime dependency. If used, treat its output as drafts to review.

---

## 1. Project Structure

```
stocks-please/
├─ project.godot
├─ GDD.md  GODOT_PLAN.md  concept.md
├─ addons/                     # reserved for editor plugins (empty for now)
├─ assets/                     # art, audio, fonts (raw + imported)
│  ├─ documents/  desk/  crt/  audio/  fonts/
├─ data/                       # .tres Resource instances (the game's content)
│  ├─ companies/  executives/  rules/  informants/ upgrades/  events/  days/
├─ src/
│  ├─ autoload/                # singletons (see §3)
│  │  ├─ GameState.gd  Economy.gd  HeatSystem.gd  DayManager.gd
│  │  ├─ TipGenerator.gd  AudioManager.gd  SaveManager.gd  EventBus.gd
│  ├─ resources/               # custom Resource class scripts (schemas, see §4)
│  │  ├─ CompanyRes.gd  ExecutiveRes.gd  RuleRes.gd  TipRes.gd
│  │  ├─ DocumentRes.gd  InformantRes.gd  UpgradeRes.gd  DayScriptRes.gd
│  ├─ desk/                    # Phase 1 physical layer
│  │  ├─ Desk.tscn  Document.tscn  Document.gd  DragController.gd
│  │  ├─ Tool_Magnifier.tscn  Tool_UVLamp.tscn  SignatureOverlay.tscn
│  │  ├─ Rulebook.tscn  Shredder.tscn  DocumentSlot.tscn  Corkboard.tscn (reassembly)
│  │  ├─ PendingBoard.tscn  PendingBoard.gd   # future-dated tips + multi-day chains (§4.7)
│  │  ├─ DeskClock.tscn                       # configurable Phase-1 timer (§3.1)
│  ├─ terminal/                # Phase 2 digital layer
│  │  ├─ Terminal.tscn  TradeScreen.gd  LeverageSlider.tscn  ResolutionFX.gd
│  ├─ ledger/                  # Phase 3
│  │  ├─ Invoice.tscn  Ledger.gd
│  ├─ phone/                   # evening meta
│  │  ├─ BurnerPhone.tscn  Shop.tscn  Dialogue.gd
│  ├─ ui/                      # HUD-lite, menus, endings
│  │  ├─ HeatMeter.tscn  DebtClock.tscn  EndingScreen.tscn  MainMenu.tscn
│  └─ fx/                      # shaders
│     ├─ crt.gdshader  heat_grade.gdshader  paper_age.gdshader
└─ tests/                      # dependency-free test scripts
```

**Principle:** *code is generic systems; `data/` is content.* Adding a company, rule, or informant means adding a `.tres`, never editing code. This is what makes 60 days of content tractable (GDD §18, §21).

---

## 2. Architecture Overview

```
                ┌──────────────┐      signals      ┌─────────────┐
                │  EventBus    │◄─────────────────►│  Autoloads  │
                │ (global bus) │                    │  (state)    │
                └──────────────┘                    └─────────────┘
                       ▲                                   ▲
        emits/listens  │                                   │ read/write
   ┌───────────────────┼───────────────────────────────────┼───────────┐
   │  Desk (Phase 1)   │   Terminal (Phase 2)   Ledger(3)   │  Phone    │
   │  documents/tools  │   trade UI/resolution  invoice     │  shop/dlg │
   └───────────────────────────────────────────────────────────────────┘
                       managed by  DayManager (phase state machine)
```

- **Decoupling via `EventBus`** (an autoload of `signal`s): e.g. `tip_approved(tip)`, `trade_executed(result)`, `heat_changed(value)`, `day_advanced(n)`. Scenes emit/listen instead of reaching into each other. Keeps the desk, terminal, and ledger independently testable.
- **Autoloads hold persistent state**; scenes are views over that state. Reloading a phase scene never loses game state.
- **`DayManager` is a finite state machine** over `INBOX → TERMINAL → LEDGER → PHONE → (advance)`, swapping which sub-scene is active and granting/spending Focus.

---

## 3. Autoload Singletons

| Autoload | Owns | Key API (sketch) |
|---|---|---|
| `GameState` | balance, net worth, debt remaining, day #, Broker Trust, act, **path** (`SYNDICATE`/`STRAIGHT`), unlocked tiers/order-types, owned upgrades, **`insider_trades_executed`** counter (Clean-Hands gate), **pending-tips board + capacity**, current ending-eligibility | `add_balance()`, `is_ending_reachable()`, `pin_tip()`, save/load hooks |
| `Economy` | inflows/outflows, margin/interest, invoice generation, bribe ledger | `build_invoice(day)`, `apply_trade_pl()`, `accrue_interest()` |
| `HeatSystem` | Heat value, sources/decay, threshold events, audit trigger | `add_heat(amount, reason)`, `decay()`, `band()`, signal `audit_triggered` |
| `DayManager` | phase FSM, Focus pool, **configurable Phase-1 clock**, day advance, **tip maturation** (unlock matured pending tips, expire passed windows, assemble completed chains) | `spend_focus(n)`, `tick_clock(delta)`, `mature_tips(day)`, `enter_phase()`, `advance_day()` |
| `TipGenerator` | procedurally builds the day's tip packets from `data/` + tier + sting rate | `generate_day(day_n) -> Array[TipRes]` (see §4) |
| `MarketSim` | public-market price-history series + public-info feed (news/earnings/ratings); advances per day; serves the charts and resolves public (no-edge) trades (GDD §5.6) | `prices(ticker, timeframe)`, `public_info(ticker)`, `tick_day()`, `resolve_public_trade(order)` |
| `AudioManager` | bus routing, adaptive layers, foley one-shots | `play(event)`, `set_tension(level)` |
| `SaveManager` | serialize/deserialize all of the above | `save(slot)`, `load(slot)` |
| `EventBus` | global signals only (no logic) | declared `signal`s |

Keep autoloads **logic + data**, never scene nodes. Views subscribe.

---

## 4. Data Model (Custom Resources)

Define `class_name` Resources so content is editor-authorable `.tres` files and the generator composes them.

```gdscript
# CompanyRes.gd
class_name CompanyRes extends Resource
@export var display_name: String          # "Microa Therapeutics"
@export var ticker: String                # "MICRO"
@export var logo: Texture2D
@export var sector: String                # "BIO", "MID", "MACRO"
@export var registry_address: String      # for letterhead checks

# ExecutiveRes.gd
class_name ExecutiveRes extends Resource
@export var name: String
@export var title: String
@export var company: CompanyRes
@export var signature_image: Texture2D    # the "true" signature card
@export var resigned_on_day: int = -1     # for "exec already left" forgeries

# RuleRes.gd  — drives Rulebook + validation
class_name RuleRes extends Resource
@export var id: String                    # "TICKER_EXACT", "FRESH_2D", "UV_BIO"
@export var unlock_day: int
@export var sector_filter: String = ""    # "" = all
@export var rulebook_text: String
@export var discrepancy_type: String      # maps to TipGenerator + validator

# TipRes.gd  — one packet (generated at runtime, but schema lives here)
class_name TipRes extends Resource
@export var company: CompanyRes
@export var executive: ExecutiveRes
@export var direction: int                # +1 long / -1 short
@export var event_text: String
@export var issued_day: int
@export var maturity_day: int             # day the trade window opens (>= issued_day; == for "today" tips)
@export var window_days: int = 1          # how long the window stays open before it expires
@export var chain_id: String = ""         # "" = standalone; shared id links parts of a multi-day chain
@export var chain_part: int = 0           # this part's index, and...
@export var chain_total: int = 1          # ...how many parts the full chain needs (§4.7)
@export var documents: Array[DocumentRes]
@export var discrepancies: Array[String]  # ids of seeded forgery tells; empty = legit
@export var is_sting: bool = false
@export var informant: InformantRes
@export var true_confidence: float        # filled as player verifies

# Also: DocumentRes (type, faces, redactions, fragments), InformantRes
# (reliability, greed, loyalty, sector, flip_risk),
# UpgradeRes (id, category ∈ {DESK,INFORMANT,MARKET,SECURITY}, cost,
#   recurring_fee, trust_gate, unlock_day, effect_hooks: Array[Dictionary]),
# DayScriptRes (scripted events/dialogue for authored beats).
```

### 4.1 The Generator (the content multiplier)

`TipGenerator.generate_day(n)`:
1. Pick tier from `GameState`; choose tip count vs. Focus budget.
2. For each tip: pick a company/exec/informant; decide legit vs. forged vs. sting (rates scale with day & GDD §14).
3. If forged/sting: seed 1+ discrepancies from the **rules active on day `n`** (so every forgery is *catchable* against the current Rulebook — GDD §7.3).
4. Build the document set (which faces show which fields; which are redacted/torn → reassembly).
5. Validation is the inverse: a `Validator` checks the player's approve/shred decision against the seeded `discrepancies` and active rules, producing the §4.6 outcome matrix and confidence.

This keeps **authoring = adding rules + companies**, while days are generated — the only sane way to hit GDD §18's scope.

---

## 5. The Document Drag System (Godot 4 port)

Core feel-defining system. Adapt the reference repo's *logic*, not its Godot‑3 nodes.

- **`Document.tscn`:** `Area2D` (input picking) → `Sprite2D`/`TextureRect` faces + `CollisionShape2D`. No physics body; we set `global_position` directly each frame while held. (Using `Area2D` avoids `CharacterBody2D` physics fighting cursor follow.)
- **Drag, no center-snap:** on press, store `grab_offset = global_position - mouse_pos`; while held, `global_position = mouse_pos + grab_offset`. Matches the repo's "don't snap center to cursor."
- **Topmost-pick (the `PaperGetter` idea):** a small `Area2D` under the cursor collects overlapping documents; pick the highest `z_index`. On grab, bump the held doc's `z_index` to top of stack and renormalize others.
- **`DragController.gd`** (one manager): owns the held doc, hover highlight, drop targets. Drop targets are `Area2D`s (`Shredder`, `DocumentSlot`, `Corkboard`, `SignatureOverlay` zone) that detect the released document and fire `EventBus` signals.
- **Tools as draggables too:** magnifier/UV lamp are documents-like objects dragged *onto* a doc; on overlap they reveal a face variant (e.g. swap to the `uv_revealed` texture, show watermark) — implemented as a shader/region reveal under the tool's footprint.
- **Layering rule from the repo:** documents must not collide on their *own* picking layer in a way that blocks selection; use collision layers/masks so `PaperGetter` sees docs but docs don't self-trigger.

### 5.1 Reassembly (Corkboard / Light Table)
- Fragments are `Document`s with edge metadata (`edges: {top,right,bottom,left} = matchKey`).
- Snap when two compatible edges are within tolerance and roughly aligned; lock the group; when all fragments locked → emit `reassembled(tip)` and reveal the true face. Rotation via right-click/scroll.
- UV/graphite reveals = shader masks toggled by the relevant tool overlapping the doc.

---

## 6. The Terminal (Phase 2)

- **`Terminal.tscn`** is a `Control` UI rendered on a sub-viewport, then drawn through the **CRT shader** (§9) so the trading screen genuinely looks like a monitor on the desk.
- **Order panel:** order-type buttons (gated by `GameState`), `LeverageSlider` (`HSlider` reskinned heavy/tactile; drives palette → yellow/red via a `ColorRect` overlay + shader uniform), position size.
- **Edge/confidence:** on unlocking a ticker, `Validator` provides `true_confidence`; the panel shows a confidence readout **before** EXECUTE (risk transparency, GDD §21).
- **Resolution math (GDD §5.3):** draw outcome from a distribution: `mean = base_edge * direction_correct * f(confidence)`, `variance = g(1-confidence) + market_floor`, then `pl = position * leverage * sample`. Add a small `bad_intel` Bernoulli (from informant reliability) that can flip the sign. Deterministic given a per-trade seed (for replay/testing).
- **Public Market mode (GDD §5.6):** an always-available watchlist tab. If no insider ticker was unlocked, the terminal opens here so TERMINAL is never a dead phase. A **`ChartView`** node renders candlestick/line price history from `MarketSim` (a `Control` drawing via `_draw()` or a `Line2D`/`MultiMeshInstance2D` for candles), beside a public-info panel (news/earnings/ratings). Public trades resolve through the **no-edge** branch: `direction_edge ≈ 0`, a small skill bonus capped low (from how the player read the chart/info), minus a fee/spread drag, with full market variance — and they add ~0 Heat.
- **Insider-usage tracking:** every EXECUTE on an *insider-unlocked* ticker increments `GameState.insider_trades_executed`. The **Clean Hands** win (GDD §11) simply requires this to remain `0` at resolution. The PDT throttle (limited public day-trades/window) is enforced by `MarketSim` while `balance < $25k`.
- **`ResolutionFX.gd`:** the slot-machine theater — animated chart ticks, accelerating click SFX (`AudioManager`), screen lock, then green-cascade or red-siren keyed to `pl`. Pure presentation over an already-decided number.
- **Mid-day events** (GDD §5.4) are pushed by `DayManager`/`EventBus` into the terminal (intraday margin call, circuit breaker, tip decay timer).

---

## 7. Ledger, Heat, Phone

- **Ledger (`Invoice.tscn`):** `Economy.build_invoice(day)` returns line items; player settles by dragging cash or clicking PAY; unpaid bribes route to `HeatSystem`; insufficient funds → fail-state check (GDD §10). Decoy-trade button calls `HeatSystem.add_heat(negative, "decoy")` at a money cost.
- **Heat (`HeatMeter.tscn`):** subscribes to `HeatSystem.heat_changed`; the desk thermometer. Threshold crossings emit `audit_triggered`/`surveillance`/`raid` → `DayManager` plays the matching event/ending. Whole-scene heat color-grade via `heat_grade.gdshader` uniform driven by Heat value.
- **Phone (`BurnerPhone.tscn`):** evening hub. A small **dialogue system** (data-driven: `DayScriptRes` lines + branches) for the Broker, dilemmas (GDD §12), and the **Shop** — the four-category Upgrades system (GDD §8.3). The shop lists `UpgradeRes` grouped by `category`, gates items on `trust_gate`/`unlock_day`, and on purchase mutates `GameState.owned_upgrades` and dispatches the upgrade's `effect_hooks` to the relevant system (e.g. `DayManager.focus_per_day += n`, `GameState.board_capacity += n`, `MarketSim.unlock_stocks(...)`, `HeatSystem.per_trade_modifier *= k`). Recurring fees register with `Economy` for nightly settlement. Then `SaveManager.save()` and `DayManager.advance_day()`.

---

## 8. Day / Phase State Machine

`DayManager` (simple FSM):

```
START_DAY → grant Focus, start the configurable Phase-1 clock (§3.1),
            mature pending tips/chains & expire passed windows (§4.7),
            TipGenerator.generate_day(n), fire scripted events
  → INBOX     (Desk active; verify; spend Focus; approvals unlock tickers)
  → TERMINAL  (Terminal active; trade unlocked tickers; market events)
  → LEDGER    (Invoice; settle; decoys; fail-checks)
  → PHONE     (Broker/dialogue/shop; save)
  → advance_day(); evaluate win/fail/ending conditions
```

Each transition checks fail/win conditions (GDD §10) and can short-circuit to an `EndingScreen`. Focus exhaustion in INBOX can fast-forward to TERMINAL (expire unprocessed tips). **TERMINAL is never a dead phase:** with zero approved tips it opens the Public Market (GDD §5.6), so there is always something to trade and the honest path is always playable.

---

## 9. Shaders & Juice

- **`crt.gdshader`** — barrel distortion, scanlines, RGB fringing, bloom, flicker; applied to the terminal sub-viewport (and optionally a global pass). Single most important visual identity piece.
- **`heat_grade.gdshader`** — full-scene desaturate/cool as Heat rises, warm on big wins (GDD §15). Uniform driven by `HeatSystem`.
- **`paper_age.gdshader`** — coffee rings, fax banding, toner noise on documents so generated docs don't look sterile.
- **Reveal masks** for UV/graphite/redaction-lift.
- Juice budget: screen-shake, lamp flicker, printer warm-up cue, stamp/shredder foley — all routed through `AudioManager` + small tween helpers. Respect the accessibility "reduce flash/shake" toggle (GDD §13).

---

## 10. Save / Load

- `SaveManager` serializes `GameState`, `Economy`, `HeatSystem`, `DayManager`, informant/upgrade state, and an RNG seed → JSON in `user://`.
- Save at end of PHONE (between days) — clean boundary, no mid-phase partial state.
- Ironman difficulty = single slot, save-on-advance only (GDD §13).

---

## 11. Milestones & Roadmap

Each milestone ends in something runnable. Estimates assume ~1 developer; treat as relative effort, not a calendar promise.

| # | Milestone | Deliverable (definition of done) | Rough effort |
|---|---|---|---|
| **M0** | **Setup** | git init, Godot 4.7 project, folder skeleton (§1), autoload stubs, dependency-free test runner, passing tests, headless CI on push. | 2–3 days |
| **M1** | **Drag prototype** | `Document.tscn` + `DragController` (Godot‑4 port, §5): drag papers, topmost-pick, drop onto Shredder/Slot. One hard-coded tip. Pure feel test. | 1 week |
| **M2** | **Verification loop** | Rulebook, registry lookup, magnifier, signature overlay; 3 doc types + 5 discrepancy types; approve/shred → §4.6 outcome; **configurable Phase-1 clock + Focus** (§3.1). Still one authored day. | 1.5–2 weeks |
| **M3** | **Trading + economy (VERTICAL SLICE)** | Terminal with long/short, leverage, confidence, resolution FX (§6); **Public Market mode with a basic `ChartView` + `MarketSim`** (the no-tips fallback and honest-path seed); Ledger with rent/fees/bribes; Heat meter; debt clock; **1 full playable Tier‑1 day** with 1 win + 1 fail ending. *This is the "is the game fun?" gate.* | 2.5–3.5 weeks |
| **M4** | **Generator + content scale** | `TipGenerator` + `Validator` data-driven (§4); 20+ companies, signature library, ~15 rules with unlock days; reassembly minigame; **Pending Board with future-dated tips & multi-day chains** (§4.7); 5 procedural Tier‑1 days that span multiple days. | 4–5 weeks |
| **M5** | **Progression, meta, narrative** | Tiers 2–3 (margin/options, stings, harder forgeries); informant roster + flipping; **full four-category Upgrades system (§8.3) with effect-hook dispatch + recurring fees**; dialogue system; scripted events; debt-clock acts; all endings (GDD §11) + ending logic. | 5–6 weeks |
| **M6** | **Art & audio polish** | CRT + heat shaders, paper aging, full foley + adaptive music, desk set-dressing progression, palette-state, accessibility options (§13). | 4–6 weeks |
| **M7** | **Balance, modes, ship** | Tune economy (§14) via playtests; Endless Desk + scenario challenges; difficulty modes; localization scaffolding; Steam export, store page, demo build (the M3 slice = demo). | 4–6 weeks + ongoing |

**Critical path:** M1→M2→M3. Do not build content (M4) or polish (M6) until the **M3 vertical slice proves the loop is fun.** If the gamble-after-verification feel doesn't land at M3, redesign before scaling — this is the project's main risk gate (GDD §21).

---

## 12. Testing Strategy

- **Dependency-free test runner** (`tests/TestRunner.gd`, no third-party addon so it never breaks on a Godot update) for pure logic: `Validator` (every §4.3 discrepancy → correct outcome), `Economy` (invoice math, interest), `HeatSystem` (sources/decay/thresholds), resolution math (seeded → deterministic distribution sanity), `MarketSim` (public no-edge path + PDT), save/load round-trip.
- **Headless CI:** run `godot --headless res://tests/TestRunner.tscn` on push (exit code = failed checks). See `.github/workflows/ci.yml`.
- **Manual playtest protocol** from M3 onward: scripted "first 5 minutes" + "can a fresh player catch the forgery without a guide?" (readability, GDD §21) + "does a loss feel fair?" (confidence transparency).
- **Seeded determinism:** every generated day + every trade resolution takes an explicit seed so bugs reproduce and balance is measurable.

---

## 13. Tooling & Optional Accelerators

- **Godot AI MCP (asset 5050):** optional — can scaffold scenes/scripts/shaders from chat inside the editor. Use for boilerplate drafts (e.g. first pass of the CRT shader or a `.tres` batch), then review/refactor by hand. Not a runtime dependency; don't let generated code bypass the §2 architecture.
- **Aseprite/Krita** for documents & desk art; **Audacity/Reaper** for foley.
- **`gdformat`/`gdlint`** (gdtoolkit) for consistent GDScript.

---

## 14. First Concrete Steps (do these now)

1. `git init`; add `.gitignore` (`.godot/`, `*.import` rules per Godot 4, `export_presets.cfg` if it holds keys, `builds/`).
2. Create the Godot 4.7 project at repo root; set renderer, 1080p stretch, window title.
3. Create autoload stubs (§3) wired into `project.godot`; declare `EventBus` signals.
4. Define the Resource scripts (§4) with `class_name`s so `.tres` authoring works in the editor.
5. Build **M1**: port the document drag (`Area2D` + offset-follow + topmost-pick) and drop it onto a Shredder area. Get the *paper feel* right before anything else.

---

## 15. Risk Register (engineering)

| Risk | Mitigation |
|---|---|
| Godot‑3 drag reference doesn't port cleanly | We deliberately re-implement with `Area2D` + manual follow (§5); keep only the z-index/topmost logic. |
| Forgery tells unreadable at runtime resolution | Art/design co-own document templates; test readability every milestone from M2; Story-mode hint layer. |
| Procedural days feel samey or unfair | Seeded generator + authored `DayScriptRes` beats for story days; Validator guarantees every forgery is catchable against active rules. |
| Scope creep past one dev | Vertical-slice gate at M3; content is data, not code; cut Tier 3 / Endless to post-launch if needed. |
| CRT/heat shaders tank perf on low-end | 2D + Mobile renderer headroom; shaders on a sub-viewport, not per-object; profile at M6. |
| Save corruption / breaking changes mid-dev | Versioned save schema; round-trip tests in CI from M3. |
| Two economies to balance (insider vs. honest path) | Tune them as separate EV curves; the Straight-Path debt recalibration (GDD §5.6) is a single data knob; measure both via seeded sims before art. |

---

*End of Godot plan. Design source of truth: `GDD.md`.*
