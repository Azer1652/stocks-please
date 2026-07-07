# Code Review Findings — M0–M3 vertical slice

Full static review of the implementation (all scripts + scenes + data), 2026-07-07.
Status is updated per fix commit. Severity: **critical** breaks gameplay/economy,
**major** is player-visible wrong behavior, **minor** is polish/consistency.

## A. Layout & rendering

| ID | Sev | Finding | Where | Status |
|----|-----|---------|-------|--------|
| L1 | critical | `ResolutionFX` is a plain `Node`, which breaks CanvasItem visibility propagation — `ChartLine`, `ResultLabel` and `ScreenFlash` ignore `Terminal.visible = false`. The green chart line draws over the desk in every phase from frame one; after a trade the "+$…" label persists into the ledger. | `src/terminal/Terminal.tscn` (ResolutionFX node), `src/terminal/ResolutionFX.gd` | **FIXED** — ResolutionFX is now a full-rect `Control` (mouse-ignore), so visibility cascades from Terminal |
| L2 | major | Heat thermometer fills top-down: `MercuryBar` is anchored to the frame's top and the script only grows `size.y`, so rising heat pours down from the ceiling. | `src/ui/HeatMeter.tscn`, `src/ui/HeatMeter.gd:18` | **FIXED** — bar bottom pinned to the frame's bottom edge, grows upward |
| L3 | major | HeatMeter `BandLabel` spans absolute x 1810→1960 on a 1920 viewport — long band names clip off-screen. Also the label text drops the `"HEAT: "` prefix after the first band change. | `src/ui/HeatMeter.tscn`, `src/ui/HeatMeter.gd:22` | **FIXED** — label moved to x 1700–1880 under the thermometer; prefix kept |
| L4 | major | `GoToMarketButton` (1620–1900 × 20–72) sits under the HeatMeter's region; the meter lives on a `CanvasLayer` so it overprints the button. | `src/desk/Desk.tscn`, `src/ui/HeatMeter.tscn` | **FIXED** — meter relocated to y 120–380, clear of both top-right buttons |
| L5 | major | Terminal `TopBar` (60–1860) runs beneath `CloseMarketButton` (1620–1860): the right-aligned `BalanceLabel` renders behind the button. | `src/terminal/Terminal.tscn` | **FIXED** — TopBar ends at x 1580, clear of the button |
| L6 | major | All scenes use fixed 1920×1080 offsets, but the stretch aspect is `expand`: non-16:9 windows stretch backgrounds while content stays pinned to the 1920 design region; `ScreenFlash` (fixed rect) won't cover wider windows. | `project.godot` | **FIXED** — stretch aspect set to `keep` (letterbox); every scene's fixed 1920×1080 layout is now always exactly what renders. Revisit if the UI later moves to anchors/containers |
| L7 | minor | `DropTargets` is a later sibling than `Documents` with equal z — resting documents render *underneath* the shredder/approve boxes. | `src/desk/Desk.tscn` | **FIXED** — `Documents` layer at `z_index 10` (still below tools at 50 and the held doc at 100) |
| L8 | minor | `ChartView` draws 29 candles at a fixed 10 px pitch (~290 px) inside a 680 px control — the chart huddles in the left half instead of filling its width. | `src/terminal/ChartView.gd` | **FIXED** — candle pitch derived from `size.x / (n-1)` |

## B. Input & dragging

| ID | Sev | Finding | Where | Status |
|----|-----|---------|-------|--------|
| I1 | critical | No topmost-pick arbitration: Godot physics picking delivers the press to **every** overlapping `Area2D`, and each `Document` starts its own drag — overlapping documents co-drag. The tools' `set_input_as_handled()` doesn't prevent this (the handled flag isn't consulted between physics-pick deliveries), so tools resting on documents likely co-drag too. The plan's `PaperGetter`/topmost-pick logic was never implemented. | `src/desk/Document.gd:45`, `src/desk/DragController.gd`, `src/desk/Tool_*.gd` | **FIXED** — DragController now arbitrates: draggables forward presses, exactly one (topmost by z, tree-order tiebreak) is grabbed; tools share the same path via `DeskTool.gd` |
| I2 | critical | Stuck drags: drag release is only detected via `_input_event` on the Area2D itself. Releasing the mouse over any `mouse_filter = STOP` Control (GO TO MARKET button, Registry `LineEdit`, watchlist buttons) or outside the window leaves the document/tool glued to the cursor forever. | `src/desk/Document.gd:62`, `src/desk/Tool_*.gd` | **FIXED** — release is handled globally in `DragController._input`, independent of what's under the cursor |
| I3 | major | TAB rulebook toggle is unreliable: UI focus traversal consumes Tab once any button has focus, and the handler also fires while the desk is hidden in other phases (hidden nodes still receive `_unhandled_input`), silently toggling the book. | `src/desk/Rulebook.gd:14`, `src/desk/Desk.tscn` | **FIXED** — toggle gated on `is_visible_in_tree()`, marks input handled, ignores echoes; desk button no longer takes keyboard focus |
| I4 | major | `SignatureOverlay.gd` is dead code — no scene instantiates it and `activate()` is never called — yet Rulebook rule 3 (`SIGNATURE_MATCH`) tells the player to perform a signature check that doesn't exist. The sting tip's only tell (no executive → "NO SIGNATURE" under UV) is not backed by any rule or validator check. | `src/desk/SignatureOverlay.gd`, `src/desk/Rulebook.gd:35`, `src/desk/Validator.gd` | **FIXED** — dead script + orphan signal removed; rule 3 reworded to the UV signature check the player can actually perform, and `Validator.detect()` now flags unsigned memos, giving the sting a catchable tell (GDD §7.3) |

## C. Game logic & economy

| ID | Sev | Finding | Where | Status |
|----|-----|---------|-------|--------|
| G1 | critical | EXECUTE spam exploit: the trade RNG seed (`day*1000 + approved_tickers.size()`) is constant within a day, EXECUTE costs nothing, never consumes the tip, and isn't locked during the resolution animation — every press re-emits the identical result; a positive one is infinite money. | `src/terminal/TradeScreen.gd:55-90` | **FIXED** — executing consumes the ticker, the button locks during resolution, and the seed advances with the executed-trade counter |
| G2 | critical | `selected_ticker` is never cleared on day advance — one approval enables insider EXECUTE forever (at the 0.5 fallback confidence) even though `begin_day()` wiped the approval. | `src/terminal/TradeScreen.gd` | **FIXED** — selection cleared on `day_advanced` and re-pointed to the next unlocked ticker after each trade |
| G3 | major | The Shredder skips `Validator.check()` entirely: shredding a legit tip costs no Broker Trust, shredding a sting gives no heat relief — half the GDD §4.6 outcome matrix is missing. `DocumentSlot`'s `"LEGIT_SHREDDED"` branch is unreachable (it only calls `check(..., "APPROVE")`). | `src/desk/Shredder.gd`, `src/desk/DocumentSlot.gd:22` | **FIXED** — Shredder runs `check(..., "SHRED")`: legit → −5 Broker Trust, sting → −5 heat (`sting_dodged`); unreachable branch removed from DocumentSlot |
| G4 | major | `tip.direction` is ignored: the trade mean is `+0.15 × confidence` for LONG regardless of the tip being a short, and `set_order_type()` is never called by any UI so order type is permanently `"LONG"` (a SHORT would have *negative* expected value). | `src/terminal/TradeScreen.gd:63-90` | **FIXED** — the order follows the verified tip's stored direction (short tips book as SHORT); the edge mean is direction-neutral positive |
| G5 | critical | The same three tips respawn every day with `issued_day = 1`, so from day 4 even the clean tip is `STALE_DATE` — no legit insider tip exists after day 3 and the insider path is dead for the rest of the campaign. | `src/desk/Desk.gd` | OPEN |
| G6 | major | `perfect_timing: true` is hardcoded on every insider trade → +10 heat each, raid after exactly 10 trades regardless of player behavior. The GDD ties the "too perfect" tell to timing/size, not to existing at all. | `src/terminal/TradeScreen.gd:89`, `src/autoload/HeatSystem.gd` | **FIXED** — hardcoded flag removed; the tell is now leverage ≥ 3× (`outsized_leverage`, +8), which the player controls |
| G7 | major | Leverage is free money: order type is always `"LONG"`, so `Economy.margin_borrowed` is never set — the 1–5× slider multiplies P/L with no interest, no margin exposure, no extra heat. Maxing it is strictly optimal, the opposite of the design. Also `margin_borrowed` is overwritten (not accumulated) per trade and zeroed by any later cash trade. | `src/terminal/TradeScreen.gd`, `src/autoload/Economy.gd:39` | **FIXED** — leverage > 1× books as `MARGIN_LONG/SHORT` (+6 heat, nightly interest); borrowing accumulates across the day and clears at settlement |
| G8 | major | The "suggested" debt installment is compulsory: the ledger settles all items or nothing, so failing to afford rent+fees+10%-of-balance is an instant `ENDING_MARGIN_CALLED` at a *positive* balance, and the player can never choose lump/chunk repayment. | `src/ledger/Ledger.gd`, `src/autoload/Economy.gd:22` | OPEN |
| G9 | critical | Position size is a hardcoded `$1000` with no UI — combined with G5, repaying $2,000,000 in 30 days is mathematically impossible; the game cannot be won. | `src/terminal/TradeScreen.gd:5` | OPEN |
| G10 | major | The stale-date rule (`FRESH_2D`) is unverifiable: the fax never shows its issue date (it appears only as the cryptic `"UID: %04d"` under UV), and the desk doesn't show the current day either. | `src/desk/Document.gd:37`, `src/desk/Desk.tscn` | OPEN |

## D. Minor / consistency

| ID | Sev | Finding | Where | Status |
|----|-----|---------|-------|--------|
| M1 | minor | DebtClock off-by-one: day 1 shows "DAYS LEFT: 29" for a 30-trading-day deadline (fail check is `day > 30`). | `src/ui/DebtClock.gd:15` | OPEN |
| M2 | minor | Rulebook loads its rules once in `_ready()` and never refreshes on `day_advanced` — day-gated rules could never appear. | `src/desk/Rulebook.gd` | OPEN |
| M3 | minor | Ledger's fail path emits `phase_changed` directly on the bus, bypassing `DayManager` — `current_phase` and the visible screen drift apart. Endings need a single entry point. | `src/ledger/Ledger.gd:52`, `src/autoload/DayManager.gd` | OPEN |
| M4 | minor | Registry lookup burns 1 Focus even for an empty query. | `src/desk/RegistryTerminal.gd:20` | OPEN |
| M5 | minor | `public_info()` headlines (momentum up/down) have zero correlation with `resolve_public_trade()` (pure `randf`) — reading the tape, the stated point of the honest path, does nothing. GDD §5.6 wants a small, capped skill edge. | `src/autoload/MarketSim.gd` | OPEN |
