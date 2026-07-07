# STOCKS, PLEASE

> *Papers, Please* at a trader's desk. Authenticate the leak, place the bet, pay the bribes, hide from the algorithm. Get rich or get raided.

A one-room financial-crime thriller where you verify forged insider tips with your bare hands, then gamble the firm's money on them — racing a debt clock while an invisible regulator quietly builds a case against you. Built in **Godot 4** (GDScript).

## Documents

| File | What it is |
|---|---|
| [`GDD.md`](GDD.md) | **Design source of truth.** Full game design: loop, verification, heat, economy, endings. |
| [`GODOT_PLAN.md`](GODOT_PLAN.md) | Architecture & milestones (M0–M7): autoloads, data model, drag system, shaders. |
| [`PLAN.md`](PLAN.md) | Detailed implementation plan for M0–M3 (the vertical-slice gate), with code. |
| [`PROJECT_GUIDE.md`](PROJECT_GUIDE.md) | Beginner-oriented map of the codebase. |
| [`FINDINGS.md`](FINDINGS.md) | Full code-review findings (22 items, layout/input/logic) — all fixed, with per-fix commits. |
| [`IDEAS.md`](IDEAS.md) | Loose backlog of unprocessed ideas. |
| [`concept.md`](concept.md) | The original seed concept (kept for history; superseded by `GDD.md`). |

## Project status

**M0–M3 vertical slice implemented** — the full day loop runs: verify faxes at the desk (drag, magnifier, UV lamp, registry, rulebook), trade unlocked tickers or the public market at the terminal, settle the invoice, advance the day; win/fail endings included. A review pass fixed 22 bugs across layout, input, and game logic (see `FINDINGS.md`).

## Getting started

1. Install **Godot 4.4+** and open the project at the repo root.
2. Run (F5): day 1 starts at the desk. Drag tips to the APPROVE SLOT or SHREDDER, inspect with the tools, TAB for the rulebook.
3. Tests: run `tests/TestRunner.tscn` (F6 in the editor), or headless:
   `godot --headless res://tests/TestRunner.tscn` — exit code = number of failures.

## Layout

```
src/autoload/    singletons: EventBus, GameState, HeatSystem, DayManager,
                 Economy, MarketSim, AudioManager, SaveManager
src/desk/        Phase 1 (verification): documents, tools, drag controller, validator
src/terminal/    Phase 2 (trading): insider panel, public market, chart, resolution FX
src/ledger/      Phase 3 (settlement): invoice + optional debt installments
src/phone/       evening wrap: save & advance
src/ui/          Main phase router, HUD (heat meter, debt clock), ending screen
data/            game content (.tres): companies, executives, tips
tests/           dependency-free test runner
```

> **Disclaimer:** This is a work of fiction. Insider trading and securities fraud are serious crimes. Nothing here is financial, legal, or how-to-crime advice.
