# STOCKS, PLEASE — Game Design Document

> Working title: **STOCKS, PLEASE** *(in-world organization: "The Alpha Syndicate")*
> Document version: 1.0 — full design pass over the seed `concept.md`.

A one-room financial-crime thriller where you verify forged insider tips with your bare hands, then gamble the firm's money on them — racing a debt clock while an invisible regulator quietly builds a case against you.

> **Pitch:** *Papers, Please* at a trader's desk. Authenticate the leak, place the bet, pay the bribes, hide from the algorithm. Get rich or get raided.

---

## 0. Reading Guide & Naming

The seed concept used the title *The Alpha Syndicate*. This document promotes **STOCKS, PLEASE** as the product title (it matches the repo name, signals the genre homage instantly, and is memorable), and keeps *The Alpha Syndicate* as the name of the shadowy insider-trading network you join in-fiction. Both are fine; pick one before marketing.

Numbers in §14 are **starting-point tuning values**, not final balance. They exist so the systems are concrete enough to prototype.

---

## 1. Overview

| Field | Value |
|---|---|
| **Genre** | Document-verification puzzle × financial sim × narrative thriller |
| **Platform** | PC (Windows/Linux/macOS). Mouse-driven. Steam first. |
| **Engine** | Godot 4.4 (GDScript) — see `GODOT_PLAN.md` |
| **Perspective** | Fixed first-person at a desk; diegetic UI (everything is a physical object or an on-screen program) |
| **Session length** | One in-game "day" = 5–12 min. Full campaign ≈ 4–8 hours. |
| **Players** | Single-player |
| **Visual style** | Lo-fi, late-90s/early-2000s CRT, cluttered physical desk, stark lamp light, rain on the window |
| **Rating target** | Mature themes (crime, gambling imagery, implied violence), no explicit content. ~PEGI 16 / ESRB M-lite |
| **Comparables** | *Papers, Please*; *Do Not Feed the Monkeys*; *Beholder*; *This Is the Police*; *Buckshot Roulette* (for the dread/slot feel); *Balatro* (for the tactile gamble) |

### 1.1 Design Pillars

Every feature must serve at least one pillar. If it serves none, cut it.

1. **The desk is the world.** You never leave the chair. Tension is built from objects you can touch, not places you can go. Diegetic-first UI.
2. **Skill in verification, gamble in execution.** *Whether* you trade is a puzzle you can master (read the rules, catch the forgery). *How much* you trade is a risk you can never fully control. Competence reduces variance; it never removes it.
3. **Greed is a ratchet.** Every system pushes you to bet bigger and dirtier. The game's job is to make stopping feel as hard for the player as it would for the character.
4. **The enemy is invisible.** No on-screen cop until the end. The antagonist is a rising meter, a tightening rulebook, and a printer that keeps spitting out bills.
5. **Authentic bureaucratic weight.** Real-sounding rules, real financial vocabulary (§22), real paperwork friction. The fiction earns its dread by feeling procedurally true.

### 1.2 Unique Selling Points

- A trading game where the "alpha" is something you **physically authenticate by hand** before you can act on it.
- A **forgery/sting** layer: the regulator fights back by feeding you poisoned tips, turning verification into a survival skill.
- A **two-meter morality engine** (Heat vs. Broker Trust) that produces genuinely different endings from the same play space.
- Tactile, satisfying "casino-as-finance-terminal" feedback that makes a spreadsheet feel like a heist.
- **Two ways to win:** cheat with insider tips (fast, hot, lethal) *or* play it straight on the public market (slow, cold, high-skill) — with a special ending for players who never touch a single illegal tip (§5.6, §11).

---

## 2. Narrative & Setting

### 2.1 Premise

You are a mid-level analyst at **Brandt-Connaught Capital**, a hedge fund in a rain-soaked, perpetually grey financial hub (think a fictional composite of Canary Wharf and Lower Manhattan). In the opening, a leveraged position you championed implodes and you personally lose the firm roughly **$2,000,000**. Your managing partner, **Marcus Brandt**, doesn't fire you. He does something worse: he gives you **30 trading days to make it back**, "off the books," or you'll be made the firm's scapegoat for the loss — a metaphorical (and the game implies, possibly literal) "termination."

That night a **burner phone** slides under your apartment door. A distorted voice — **"The Broker"** — offers you into *The Alpha Syndicate*: a steady drip of insider tips from corporate sources, in exchange for a cut. It looks like the only realistic path to repay the debt in time — though you *can* refuse, and try to claw it back the legitimate way (the **Straight Path**, §5.6).

### 2.2 Three-Act Structure

The campaign is split into acts that re-frame the same loop:

- **Act I — Survival (Days 1–30): "Pay the man."** Singular goal: repay the $2M debt before the deadline. Tips are small (penny stocks), tools are crude, Heat barely matters yet. This act teaches all systems under low stakes but a hard clock.
- **Act II — Ambition (Days 31–~60): "Now you want more."** The debt is gone but the Broker won't let you walk, and neither will your own greed. Bigger tips, bigger Heat, the regulator wakes up. Branching: chase the Kingpin number, or quietly build an exit.
- **Act III — Exposure (final days, variable): "The net closes."** Heat-driven endgame. An SEC investigator (**Agent Doyle**, never seen, only felt — letters, audit requests, a clicking on the phone line) is now actively building a case. Every action is a countdown. Resolves into one of the endings (§11).

### 2.3 Characters

| Character | Role | Function in systems |
|---|---|---|
| **You** | Disgraced analyst | The hands on the desk. Unnamed/customizable. |
| **Marcus Brandt** | Managing partner / your boss | Sets the debt clock (Act I), calls to apply pressure, never satisfied. Source of expense pressure. |
| **The Broker** | Voice of the Syndicate (burner phone) | Delivers tips, demands cuts, gates upgrades, controls **Broker Trust**. Ambiguous: ally or handler? |
| **Informants** (roster) | Named corporate sources (e.g. *Priya, the biotech lab tech*; *Hollis, the disgruntled accountant*; *"Quartz", the unknown macro source*) | Each tip is attributed to one. They have reliability, greed, and a flip risk (§8.2). |
| **Agent Doyle** | SEC/regulator (off-screen) | The Heat antagonist. Author of warning letters, audit demands, and the final raid. |
| **Vanya** | Your "accountant" / fixer (unlockable) | Laundering and Heat-reduction services for a fee. The closest thing to a friend; can be a moral anchor or another leech. |

### 2.4 Tone

Claustrophobic, darkly comic in the bureaucracy, genuinely tense in the gamble. The humor is in the absurd paperwork ("Form 13-D(ecoy): Voluntary Disclosure of Intentional Incompetence"); the dread is in the silence between the fax machine going quiet and the boots in the hallway.

---

## 3. Core Gameplay Loop

The player is confined to the desk. A day runs on an in-fiction **wall clock** (visual, on the desk) from **9:00 AM (market open) to 4:00 PM (market close)**, then an after-hours wrap. Time advances per *action*, not in real time — there is a soft "actions remaining" budget so the player can't verify infinitely, but no twitch pressure. (See §3.1.)

```
            ┌─────────────────────────────────────────────┐
            │                 ONE DAY                       │
            └─────────────────────────────────────────────┘
 9:00  PHASE 1 — THE INBOX (Verification)   [clock ticking toward open]
        • Read today's Rulebook updates
        • Faxes / fragments arrive (some for TODAY, some post-dated)
        • Authenticate or reject each tip (tools, cross-ref, reassembly)
        • APPROVE → act today, OR pin to the PENDING BOARD if it matures
          on a future day / needs parts collected over days (§4.7)
        • SHRED → discard.   Beat the clock or unprocessed tips expire.
                              │
 ~11:00 PHASE 2 — THE TERMINAL (The Gamble)
        • For each unlocked ticker: choose order type, set leverage
        • EXECUTE → slot-machine resolution → P/L applied
        • React to mid-day market events
        • No tips approved? The PUBLIC MARKET is always open — read the
          charts + public info and speculate (§5.6); the honest, low-Heat path
                              │
 16:00 PHASE 3 — THE LEDGER (Survival)
        • Printer issues the daily invoice
        • Pay rent, fees, margin interest, debt installment
        • Pay informant bribes (or don't — Heat ↑)
        • Optional: decoy trades to bleed off Heat
                              │
 EVENING — THE PHONE (Meta)
        • Broker call: trust changes, next-day teaser, dilemmas
        • Black-market shop: spend on upgrades
        • Save. Advance to next day. Check debt clock & Heat.
```

### 3.1 The Action Economy: Focus + Time Pressure

Phase 1 is paced by **two layers** the designer can tune independently:

**Layer 1 — Focus (the budget).** Each day grants a pool of **Focus** (actions). Using a tool, flipping a document, running a database query, reassembling a fragment, and executing a trade each cost Focus. When Focus runs out, the day ends and unprocessed tips expire. Focus:
- Forces prioritization (you can't verify *everything* — which tip is worth the scrutiny?),
- Scales difficulty (later days give more tips than Focus can cover),
- Is itself **upgradeable** (faster fax / extra clerk, §8.3).

**Layer 2 — The Clock (configurable time pressure).** Over the Focus budget sits an optional **real-time countdown** to market open: the wall clock actually ticks, the fax queue backs up, and individual tips can carry a "window closes at HH:MM" stamp. When the clock runs out, unprocessed tips expire just as on Focus exhaustion. The clock is **fully configurable** (see §13): **Off / Relaxed / Standard / Strict** — a tunable urgency dial rather than a fixed rule. This satisfies players who want real pressure without forcing twitch stress on those who don't (accessibility: it can be disabled entirely, leaving the calm-but-deliberate Focus-only experience).

Design intent: Focus governs *how much you can do*; the Clock governs *how calmly you can do it*. Together they make triage — "which of today's tips deserves my scrutiny before the bell?" — the core Phase-1 tension.

---

## 4. Phase 1 — The Inbox (Verification)

This is the heart of the game and the largest design surface. It is the *Papers, Please* layer reskinned for financial forgery.

### 4.1 The Rulebook

A physical, tabbed binder on the desk. The player opens it to a relevant page. It states, for the **current day and tier**, what makes a tip *actionable and legal-to-act-on-within-the-fiction* (the Syndicate's operational rules — not real law, though flavored by it, see §22). Rules accumulate and occasionally **contradict or update**, exactly like *Papers, Please*'s ruleset creep. Examples:

- "A tip is valid only if the **ticker symbol** matches the registry exactly (case- and digit-sensitive)."
- "Tips dated **more than 2 trading days old** are stale — shred."
- "The **executive signature** on the source memo must match the signature card on file."
- "As of Day 12: any tip from sector **BIO** must carry a **UV watermark**. No watermark = forgery."
- "As of Day 20: macro tips require a **two-fragment match** (§4.4)."

The Rulebook is the player's checklist. Missing a rule is how you get stung.

### 4.2 The Documents

Each "tip packet" can contain several document types, which the player drags around the desk, overlaps, and inspects:

| Document | Contains | Used to verify |
|---|---|---|
| **The Tip Fax** | Company name, ticker, claimed event ("FDA approval Tuesday"), direction (long/short), source name, date | The core claim |
| **Source Memo** | Internal-looking letter with an executive signature & letterhead | Signature & letterhead authenticity |
| **Signature Card** (in a desk binder) | Known-good executive signatures | Cross-reference vs. memo |
| **The Registry** (CRT program) | Official ticker ↔ company-name ↔ logo lookup | Catch ticker/logo/name forgeries |
| **Filing Excerpt** | A faux SEC-style filing snippet | Date/material-fact consistency |
| **Fragments** | Torn/redacted pieces of a leaked doc | Reassembly puzzle (§4.4) |

### 4.3 Discrepancy Taxonomy (what makes a forgery)

The player's job is to find the lie. The generator (see `GODOT_PLAN.md` §4) seeds zero or more discrepancies per packet. Catalogue:

1. **Ticker spoof** — `M1CRO` vs `MICRO`, `0` for `O`, transposed letters.
2. **Name/logo mismatch** — registry shows a different company for that ticker, or an outdated logo.
3. **Stale date** — tip dated beyond the freshness window.
4. **Signature mismatch** — memo signature ≠ signature card (curve, slant, missing flourish).
5. **Letterhead/era error** — old address, defunct division, wrong fiscal year.
6. **Missing security feature** — no UV watermark, no embossed seal (revealed only by the right tool).
7. **Internal contradiction** — fax says "long," memo describes a recall (should be short).
8. **Impossible event** — earnings date on a weekend/holiday; exec who already resigned.
9. **Sting markers** — subtle, rule-gated tells that flag a *regulator-planted* tip (acting on it is catastrophic, §7.3). Tells escalate in subtlety over the campaign.

A clean packet has **no** discrepancies and should be approved. A forged/sting packet has at least one and should be shredded. The skill curve is: more rules + more documents + subtler tells + less Focus.

### 4.4 The Reassembly Minigame (from the seed's "obscured documents" idea)

Higher-value tips arrive **redacted, torn, or shredded** and must be physically reconstructed before they can be verified:

- **Torn fragments:** drag 3–6 paper pieces onto a **light table**; rotate and snap edges together (edge-matching, like a small jigsaw). The completed sheet reveals the true ticker/event.
- **Redaction lift:** slide a redacted doc under the **UV lamp** or rub a **graphite pencil** over an indented page to reveal hidden text underneath the black bars.
- **Overlay match:** hold two semi-transparent fragments against the lamp so their text aligns into a readable whole.

Reassembly is optional-but-rewarding: it gates the biggest tips, costs Focus, and **raises confidence** (§5.3) when done correctly. Botching it (wrong edges, incomplete) yields a low-confidence, high-variance trade.

### 4.5 Desk Tools

Tools are draggable objects; some are upgrades (§8.3). Each costs Focus to use.

- **Magnifying glass** — zoom a region to read fine print / spot ticker spoofs.
- **UV lamp** — reveal/verify watermarks and lift some redactions.
- **Signature overlay** — drag the signature card on top of the memo to compare.
- **Graphite pencil** — reveal indented/erased text.
- **Light table / corkboard** — the reassembly surface.
- **The Registry terminal** — type a ticker, get the official record.
- **Stamp** — APPROVE (green) / REJECT.
- **Document slot** — physically feed an APPROVED tip into the terminal to *unlock its ticker for trading*.
- **The Shredder** — destroy a tip you judge forged/sting. Satisfying, irreversible, and the only safe response to a sting.

### 4.6 Verification Outcomes

| Your action | Tip was legit | Tip was forgery | Tip was a regulator **sting** |
|---|---|---|---|
| **Approve** (feed to terminal) | ✅ Ticker unlocked, edge available | ⚠️ Tradeable but it's garbage info → likely loss; Broker Trust ↓ | ☠️ **Heat spike / possible instant bust** (§7.3) |
| **Shred** | ❌ Missed opportunity; Broker Trust ↓ slightly | ✅ Correct, no penalty | ✅ Correct, Heat ↓ slightly (you dodged the trap) |

This 3×2 matrix is the core decision tension: shredding is safe but the Broker punishes timidity; approving is profitable but stings are lethal. Reading the Rulebook well is what separates the two.

### 4.7 The Pending Board — Future-Dated Tips & Multi-Day Chains

Not every tip is for *today*. The Inbox feeds a physical **Pending Board** on the desk (a calendar/corkboard) where verified-but-not-yet-actionable tips wait. Two mechanics live here:

**Future-dated tips.** Many tips carry a **maturity day** — the event happens, and the trade window opens, on a specific later day ("FDA verdict: Thursday"). You verify the tip *now*, while its documents are fresh and against *today's* Rulebook, then pin it to the board. On its maturity day the ticker unlocks in the Terminal (§5). This turns Phase 1 into pipeline management: you're cultivating a slate of upcoming plays, not just reacting to the morning fax.
- **Windows open and close.** Act too late and the edge is gone (the news has gone public); a tip whose maturity day passes unused expires off the board. Acting early dilutes the edge.
- **Tips can spoil.** Before maturity, a tip can be invalidated — a market event cancels the deal, or a chain partner turns out to be a sting (§7.3). Holding alpha is itself a gamble; the board is a portfolio of risk, not a guarantee.

**Multi-day chains.** The biggest opportunities arrive as **parts spread across several days**: Monday names a merger but redacts the acquirer; Wednesday delivers the acquirer; Thursday, the price. No single part is tradeable alone. You collect them on the board over time and assemble them — a cross-day extension of the §4.4 reassembly puzzle. Only a *complete, correctly-assembled* chain unlocks the full ticker and maxes its confidence (§5.3). A partial chain can be played early at low confidence and high variance — a genuine temptation when the debt clock is loud.
- **Capacity & assistance are upgradeable.** How many tips/chains the board can hold, and how much help you get assembling chains, are **Informant-Network upgrades** (§8.3). Early game you must triage which future plays are worth a precious slot.

**Heat interaction.** Trading *exactly* on a tip's maturity day is the textbook "too-perfect timing" tell (§7.2) and spikes Heat. Experienced players **ladder** in around the window, or pad the day with public-market trades (§5.6), to blur the signal — turning the pipeline into a Heat-management puzzle, not just a profit one.

---

## 5. Phase 2 — The Terminal (The Gamble)

Once a ticker is unlocked, the CRT becomes a deliberately seductive "casino dressed as Bloomberg terminal."

### 5.1 Order Types

Unlocked progressively (§9):

- **Long (cash):** buy with your own money. Capped upside/downside. Low Heat.
- **Short:** profit if it falls. Required for "bad news" tips. Slightly higher Heat.
- **Margin (Long/Short):** borrow to amplify. **Interest accrues nightly** (§6). Turns the screen warning-yellow.
- **Options (Calls/Puts):** binary-feeling, explosive payout/loss. Highest Heat per dollar; flagged by regulators (§7).

### 5.2 Leverage Sliders

Heavy, tactile sliders set position size and leverage. Pushing into borrowed territory shifts the screen palette toward yellow → red and increases both the payout multiplier and the **Heat generated** and the **margin interest** owed. This is the greed ratchet made physical.

### 5.3 Edge & Confidence (why this isn't pure RNG)

A resolved trade's outcome is drawn from a distribution shaped by player skill, not a coin flip:

- **Direction edge:** a correctly-verified legit tip tells you the *true* direction with high probability. Acting against a verified tip, or acting on a forgery, removes the edge.
- **Confidence (0–100%):** rises with verification thoroughness — every rule checked, fragments fully reassembled, signature matched. Confidence **narrows the outcome distribution** and shifts its mean toward profit.
- **Residual market variance:** even a perfect tip has a variance floor — "the market" can still surprise you. Tips also carry a small **bad-intel chance** (the insider was wrong, or it was a soft setup), so blind max-leverage on every tip eventually ruins you.
- **Leverage** multiplies the *whole distribution* (both tails). High leverage on high confidence = the optimal-but-loud play (Heat). High leverage on low confidence = how players go bankrupt.

**Result:** mastery looks like *verify thoroughly → size up only on high confidence → keep leverage proportional to confidence and to your Heat budget*. The gamble still *feels* like a gamble (§5.5) but rewards the careful player over many trades. *(Public-market trades have no insider edge at all — see §5.6.)*

### 5.4 Mid-Day Market Events

Random/scripted events that fire during Phase 2 to keep trading reactive:

- **Breaking news ticker** — a real market move that helps or hurts open positions; sometimes confirms a tip early, sometimes a head-fake.
- **Circuit breaker** — trading halts; you can't exit for N actions (tension on leveraged positions).
- **Margin call (intraday)** — if a leveraged position drops past a threshold, you must post more capital *now* or it's force-liquidated at a loss.
- **Tip decay** — an unlocked ticker's edge erodes the longer you wait to act (don't sit on alpha).

### 5.5 The Resolution (sensory rush)

On **EXECUTE**: the screen locks, the chart ticks violently, mechanical clicks accelerate like a roulette wheel slowing, then resolve into a green cascade (profit) or a red siren (loss). Magnitude maps to the drawn outcome. This is pure feel — the *math* was decided by §5.3; the *theater* sells it. Critical wins/losses get bespoke flourishes (screen-shake, lamp flicker, the printer ominously warming up).

---

### 5.6 The Public Market — Regular Day Trading (the honest path)

The terminal's other half is **always open**: a public **watchlist** of stocks the player can speculate on using *only* legally-available information. This is the fallback when no insider ticker is unlocked — if the player approved no documents in Phase 1, the terminal opens straight to the watchlist so they're never stuck with nothing to do — and it's a deliberate, viable strategy in its own right.

**What the player sees, per stock:**
- A **price-history chart** (candlestick/line, switchable timeframes) to read trend, support/resistance, momentum, and volatility.
- **Publicly available info:** news headlines, the *public* earnings calendar, sector indices, analyst ratings, volume, 52-week range.

The contrast with insider tips is the whole design: a verified tip tells you the *future*; public info only tells you what the market already knows. There is no tip, no confidence rating, and no guaranteed direction. **You read, and you guess.**

**How it differs mechanically:**
- **No insider edge.** In the §5.3 model a public trade has direction-edge ≈ 0; the only edge comes from the player *reading the chart and public info well*, and it's capped low (most information is already priced in). A small fee/spread drag means careless or random trading slowly bleeds. → Regular trading is **lower expected value and higher skill** than insider trading. That is the point.
- **Cold, not hot.** Public trades generate little to no Heat — you look like an ordinary retail investor. The honest path is the *low-Heat* path. (It overlaps with, but is distinct from, deliberate decoy losses in §6.4: a decoy throws money away to cool Heat on purpose; regular trading is a genuine attempt to profit that *happens* to stay cold.)
- **Constrained early.** With a sub-$25,000 account the player is throttled by the Pattern Day Trader rule (§22): a limited number of day trades per rolling 5-day window. This bites the honest path hardest in Act I and is where that real-world rule finally has teeth.

This fulfills the very first seed idea — *"Win game with regular trading"* — and it carries its own win condition and ending (§10, §11).

**Balance note / the Day-1 choice.** Repaying a $2M debt in 30 days purely on legitimate speculation is far harder than with insider tips. To keep the honest path *fair rather than impossible*, when the burner phone first arrives the player may **decline the Syndicate** and commit to the **Straight Path**, which recalibrates the debt terms (a longer clock and/or lower interest) for a balanced legitimate run, suppresses incoming tips, and shrinks Phase 1 to a minimum. Players who keep the phone but simply *choose* never to act on a tip are playing the hardest, self-imposed version — the game tracks this and rewards it as the rarest victory (§11, *Clean Hands*).

## 6. Phase 3 — The Ledger (Survival / Economy)

At market close, the desk printer issues the **daily invoice**. The player must settle it by dragging cash chits or clicking PAY. Running out of money mid-settlement triggers fail states.

### 6.1 Inflows

- Realized trading P/L.
- (Rare) Broker bonuses for streaks of correct verification.

### 6.2 Outflows (the squeeze)

| Item | Notes |
|---|---|
| **Rent** | Flat daily. Non-negotiable. |
| **Terminal / data fees** | Flat daily; rises with terminal upgrades. |
| **Margin interest** | % of outstanding borrowed money, nightly. The leverage tax. |
| **Debt installment** | Act I: progress toward the $2M. Can pay lump or in chunks; missing the *final* deadline = "Terminated" ending. |
| **Informant bribes** | Each active informant expects a **cut of profits from their tip**. Pay → trust maintained. Skip → Heat ↑ and flip risk ↑ (§8.2). |
| **Fixer/lawyer retainers** | If hired (§8.3). |

### 6.3 The Debt Clock

A prominent desk object (a sticky note on the monitor bezel, updated daily): **"OWED: $X — DAYS LEFT: N."** It is the spine of Act I and the single clearest source of pressure. Hitting zero owed before the deadline transitions to Act II; failing the deadline is a hard fail (§10).

### 6.4 Decoy Trades (Heat sink, money cost)

After settling, the player may deliberately place **losing or random retail-style trades** to make their history look incompetent and ordinary. This **lowers Heat** at the cost of real money. It's the game's pressure-release valve and a deliciously perverse mechanic: to stay free you must *practice losing convincingly.*

---

## 7. Heat & The Law

### 7.1 The Heat Meter

A persistent gauge on the desk (a thermometer-style gizmo, or a rising stack of "case file" paper). Heat represents how much suspicion Agent Doyle has accumulated. It **decays slowly** day over day, and faster via decoy trades, a hired lawyer, or laundering.

### 7.2 Heat Sources (the tells that make you look guilty)

- **Too-perfect timing** — buying the day before news that you "couldn't have known."
- **Outsized leverage / options volume** — statistically improbable conviction.
- **Sector clustering** — repeatedly nailing trades in one sector flags a source there.
- **Stiffing informants** — disgruntled sources whisper to regulators.
- **Acting on stings** (§7.3) — the single biggest spike.
- **Win streaks** — improbable consistency. (Encourages occasional decoys even when you don't strictly need them.)

> **Note — regular day trading runs cold.** Trades placed on the public market (§5.6) generate little to no Heat: a retail investor reading public charts is doing nothing suspicious. This is what makes the honest path the *low-Heat* path, and why a player can also use light public-market activity to organically dilute a guilty-looking history.

### 7.3 Stings (the regulator fights back)

From mid Act II, some tips in the Inbox are **regulator-planted**. They *look* like premium alpha. Acting on one is the worst outcome in the game: a large immediate Heat spike, possible instant escalation to the raid if Heat was already high, and a Broker Trust hit (he's furious you got sloppy). The only defense is verification: stings always violate a Rulebook condition — you *can* catch them, but the tells grow subtle. This makes Phase 1 skill matter more as the stakes rise.

### 7.4 Heat Thresholds & The Audit

| Heat band | Consequence |
|---|---|
| **Low** | Nothing. |
| **Elevated** | Warning letter from the regulator (flavor + a hint at what's flagged). |
| **High** | **Audit event:** the regulator demands your trade ledger. A mini-phase where you choose which records to surrender, which to "lose," and which to launder via your fixer. Handled well → Heat drops; handled badly or refused → Heat ↑ and a strike. |
| **Critical** | Surveillance: random extra scrutiny, a clicking phone line, an informant goes quiet. |
| **Maximum** | **The Raid.** → *Scapegoat* ending (§11). |

### 7.5 Broker Trust (the second meter)

Separate from Heat. Rises when you act decisively on good tips and pay your cuts; falls when you shred legit tips, blow trades, or get stung. Trust gates **tip quality, upgrade access, and which endings are reachable** (the Whistleblower escape requires having collected specific evidence faxes the Broker only sends at high trust — see §11). The Heat/Trust tension is the moral engine: the safest play (shred everything, stay cold) starves your Trust and your bank; the most profitable play burns Heat. Endings live at the corners of this 2D space.

---

## 8. Meta-Systems

### 8.1 Tiers & Tip Sourcing

See §9. Each tier draws tips from different informant archetypes with different risk/reward and Heat profiles.

### 8.2 Informant Roster

Tips are attributed to **named informants**, each a small relationship sim:

- **Reliability** — chance their intel is accurate (affects bad-intel chance in §5.3).
- **Greed** — size of the cut they demand.
- **Loyalty / flip risk** — if repeatedly stiffed or if Heat is high, an informant may **flip** and become a Heat source, or vanish (losing that tip stream). Some can be **bought out** permanently (an upgrade) or **silenced** via the fixer (a dark moral choice with consequences).

This turns the bribe line-item into a portfolio decision: which sources are worth keeping?

### 8.3 The Upgrades System

A first-class progression layer, accessed each evening via the burner phone (black-market upgrades) and the brokerage (legitimate ones). Upgrades are **persistent**, are the primary money sink — keeping cash meaningful when you're flush — and fall into four categories. Some carry recurring fees; some are gated by Broker Trust or story day; some raise Heat just to own.

**1 — Desk & Verification** *(get through Phase 1 faster, catch subtler forgeries, survive the clock)*

| Upgrade | Effect |
|---|---|
| Better magnifier / desk lamp / UV kit | Reveal subtler tells (§4.3) |
| Second monitor | Registry + chart visible at once → less Focus per cross-reference |
| Faster fax / extra clerk / sorting tray | More Focus per day **and eases the Phase-1 clock** (§3.1) |
| Signature-analysis software | Auto-flags candidate signature mismatches for review |

**2 — Informant Network** *(better intel, more of it, held longer)*

| Upgrade | Effect |
|---|---|
| Recruit new informant | Add a source covering a new sector/tier |
| Source grooming | Raise an informant's reliability / lower their greed / cut flip-risk (§8.2) |
| Informant buyout | Permanently lock a source's loyalty |
| Bigger Pending Board | More slots to hold future-dated tips & multi-day chains (§4.7) |
| Analyst / chain desk | Hints toward assembling chains; faster reassembly |

**3 — Market Access** *(bigger markets, more stock, more firepower — serves both paths)*

| Upgrade | Effect |
|---|---|
| Tier / sector access | Unlock or *broaden* insider tiers earlier; more companies per sector (complements the Trust-gated unlocks in §9) |
| Expanded public watchlist | More tradeable stocks, extra chart timeframes, premarket data — directly grows the honest path (§5.6) |
| Additional exchanges | International / after-hours markets; new event types |
| Margin & options desks | Unlock leverage, shorting, and options earlier; raise leverage caps |

**4 — Security & Laundering** *(stay cold, survive audits, enable the exit)*

| Upgrade | Effect |
|---|---|
| Encrypted line / VPN | Reduces Heat per trade (recurring fee) |
| Lawyer (Vanya retainer) | Buffers Heat; improves audit outcomes (§7.4) |
| Accountant / shell companies | Faster Heat decay; **required for the Kingpin exit** (§11) |
| Decoy automation | Auto-places convincing decoy trades (§6.4) to a set budget |
| Tip insurance | One-time refund on a bad trade |

**Tuning intent:** Category 1 keeps Phase 1 survivable as it gets harder; Categories 2 and 3 are how you *scale up* (and both serve the insider **and** honest paths); Category 4 is the tax you pay to keep playing. A Straight-Path / Clean-Hands run (§5.6) leans on Categories 1 and 3 and largely ignores 2 and 4 — a distinct upgrade build, and part of what makes that path play differently rather than just being "the same game without tips."

---

## 9. Progression & Tiers

Tier unlocks are gated by **cumulative net worth + Broker Trust + story day**. Each tier escalates document complexity, payout, and Heat.

1. **Tier 1 — Penny Stocks (Act I).** Bribing low-level lab techs for clinical-trial results. Simple single-fax tips, few rules, forgiving Heat. Long-only at first, then short. *Teaches verification.*
2. **Tier 2 — Mid-Cap Corporate (late Act I / Act II).** Stolen earnings reports from disgruntled accountants. Multi-document packets, signature checks, the first stings, margin unlocked. *Teaches risk management.*
3. **Tier 3 — Macro / Sovereign (Act II–III).** Leaked interest-rate decisions, "hacked" government terminals. Heavy reassembly puzzles, subtlest forgeries, options unlocked, market-breaking payouts, brutal Heat. *Teaches the endgame brinkmanship.*

A fourth, hidden tier (**"The Inner Circle"**) can open at very high Trust for the Kingpin route — single, enormous, all-or-nothing plays.

**The public market (§5.6) is available from Day 1 and is independent of tiers.** Tiers gate only *insider* opportunities; the honest, regular-day-trading path is open for the entire campaign, throttled early by the PDT rule rather than by Trust or story progress.

Within both paths, **Market Access upgrades** (§8.3, Category 3) purchase *breadth* — more stocks per sector, an expanded public watchlist, extra exchanges, higher leverage caps, and earlier margin/options access — a money-gated axis of growth separate from the Trust-gated tier unlocks above.

---

## 10. Win & Fail Conditions (explicit)

### Win conditions
- **Survive Act I:** repay the $2M debt on or before the deadline. *(Mandatory gate, not the final win.)*
- **Kingpin (true win):** reach **$50,000,000** net worth and complete the offshore-exit sequence (requires the laundering upgrade). → Ending 4.
- **Whistleblower (escape win):** at high Heat *and* having collected the required evidence faxes, accept the regulator's deal. → Ending 3.
- **Regular Day Trader / Clean Hands (win):** reach the win targets (clear the debt and survive to the campaign's resolution / hit the "go-straight" number) having **never executed a single insider trade** — every tip shredded or ignored, all profit earned on the public market. → Ending 6. *The hardest, lowest-Heat victory; directly fulfills the seed's "Win game with regular trading."*

### Fail conditions
- **Heat = Maximum** → the Raid. → Ending 1 (*Scapegoat*).
- **Account balance goes negative** and cannot be covered at settlement (leverage wipeout). → Ending 2 (*Margin Called*).
- **Miss the debt deadline** in Act I. → Ending 5 (*Terminated*) — *new ending added in this pass.*
- **Act on a sting while Heat is already Critical** → immediate Raid (a "fast fail" variant of Ending 1).

Soft-fail feedback (not game-over): missed tips, low Trust, a botched audit — these degrade your position and narrow which endings remain reachable.

---

## 11. Endings

The campaign resolves by reading the player's position in **(Heat, Trust, Net Worth, debt status)** space.

- **Ending 1 — The Scapegoat (fail).** Heat maxed or a Critical-Heat sting. The CRT cuts to black; boots in the hall; a battering ram. 20 years federal. *The firm and the Broker walk; you take the fall.*
- **Ending 2 — Margin Called (fail).** Balance negative beyond recovery. "FUNDS INSUFFICIENT." The power is cut. You sit bankrupt in the dark. *The market, not the law, destroyed you.*
- **Ending 3 — The Whistleblower (neutral/escape).** High Heat + sufficient evidence faxes. You wear a wire, surrender the terminal, avoid prison — banned from finance forever, ending in a grey minimum-wage cubicle. *Freedom, hollow.*
- **Ending 4 — The Kingpin (true win).** $50M + offshore exit. You wire funds through cascading shells, smash the hard drive with the desk hammer, and the ticker tape becomes crashing waves on a non-extradition beach. *You won the game and lost your soul — or did you win cleanly? Left ambiguous.*
- **Ending 5 — Terminated (fail, Act I).** Missed the debt deadline. Brandt's "termination" is enacted off-screen; cold, abrupt, no fanfare — the bleakest ending precisely because it's so mundane. *You never even made it to the big leagues.*
- **Ending 6 — Clean Hands / The Honest Broker (win, hardest).** You hit the win targets without ever touching insider info — every tip shredded or ignored, every dollar earned reading public charts. There's no offshore beach and no raid: just a clean trading record, the debt cleared, and a quiet sunrise over the same grey city. The burner phone, never used, you finally drop into a glass of water; its number stops calling. You beat the market the hard way, and you can sleep. Logged in the case-file screen (§20) as the rarest, lowest-Heat ending. *(Distinct from Ending 7: Clean Hands means you never cheated at all.)*
- **(Stretch) Ending 7 — The Quiet Exit (hidden "good" ending).** Use insider tips to repay the debt, *then* deliberately wind down: shred every subsequent tip, pay off all informants, let Heat decay to zero, and walk away with modest savings before a target day. Hard to achieve because every system fights it. The game's secret thesis: *the only winning move is to stop.*

---

## 12. Random Events & Dilemmas

Injected via the evening phone call or the morning inbox to keep runs distinct and force moral choices:

- An informant demands **double their cut** "or I talk." Pay, refuse (Heat↑/flip), or have Vanya "handle it" (dark).
- A tip that's **too good** — verifies clean but every instinct says trap. (Sometimes it *is* clean; sometimes it's the subtlest sting.)
- **Brandt calls** mid-Act-I to move the deadline up by 3 days "because the board is asking questions."
- A **market crash** day: all tips are shorts, Heat scrutiny doubles, fortunes are made or ended.
- A **rival analyst** at the firm starts trading suspiciously like you — share the Broker, or burn them?
- The regulator offers **leniency now** for a smaller payout — a tempting early Whistleblower offramp.

---

## 13. Difficulty, Accessibility & Modes

### Difficulty
- **Story / "Just the heist":** generous Focus, **Phase-1 clock off or relaxed**, forgiving Heat, slower stings, hint highlights on discrepancies.
- **Analyst (default):** as designed, **standard Phase-1 clock**.
- **Insider / Ironman:** less Focus, **strict Phase-1 clock**, ruthless Heat, single save slot, no rewinds.

### Accessibility
- Colorblind-safe palettes for the green/red gamble and the yellow leverage warning (use shape/texture too, never color alone).
- Adjustable text size for fine print; a "magnify everything" toggle.
- Optional discrepancy hints; optional reduced screen-shake/flash for the resolution sequence (photosensitivity).
- **Configurable Phase-1 clock** (Off / Relaxed / Standard / Strict): time pressure is a tunable layer over the Focus economy (§3.1), separate from difficulty and fully disableable for accessibility.
- Full mouse + keyboard; remappable.

### Modes (post-campaign / replay)
- **Endless Desk:** procedurally escalating days; score = days survived × net worth, Heat-adjusted. Daily seed leaderboard.
- **Scenario challenges:** hand-authored single-day puzzles (e.g. "5 tips, 3 stings, half the Focus").

---

## 14. Economy Tuning (starting values — to be balanced)

Illustrative numbers so the prototype is concrete. **All subject to playtest tuning.**

| Parameter | Start value |
|---|---|
| Starting balance | $25,000 |
| Debt owed (Act I) | $2,000,000 |
| Act I deadline | 30 trading days |
| Daily rent | $1,200 |
| Daily terminal/data fee | $800 |
| Margin interest (nightly) | 1.5% of borrowed |
| Tier 1 tip payout (no leverage, high confidence) | +20–60% of position |
| Informant cut | 10–25% of that tip's profit |
| Focus per day (Tier 1) | 12 actions; +scaling with upgrades |
| Heat per high-leverage options trade | large; per cash long | small |
| Heat decay | ~5%/day passive; +15% per decoy trade |
| Sting frequency | 0% (Act I) → ~1 in 6 tips (Act III) |
| Kingpin target | $50,000,000 |

Design intent: Act I should be *winnable but tight* — the player should finish the debt with little margin if they play safe, or comfortably if they take (Heat-incurring) risks, setting up Act II's "do I stop?" question.

---

## 15. Art Direction

- **Setting render:** one fixed camera on a cluttered desk; a single warm desk lamp against cold blue window light; rain streaks and occasional lightning on the window behind the monitor.
- **The CRT:** authentic curvature, scanlines, bloom, color fringing, slight flicker (shader, see Godot plan). Two visual languages collide: warm, tactile, paper-and-ink *physical* layer vs. cold, glowing, pixel *digital* layer.
- **Documents:** hand-aged paper, coffee rings, fax-machine banding, toner smudges, redaction bars, torn edges. Forgery tells must be *readable* at the game's zoom level — art and design co-own this.
- **Palette shift as state:** the whole scene subtly desaturates and cools as Heat rises; warms and brightens on a big win. The leverage warning yellow and the loss-siren red are the only loud colors.
- **Progression as set-dressing:** the desk visibly accrues wealth and paranoia over the campaign — better hardware, but also more empty bottles, more shredded paper, taped-over the webcam, blackout curtains.

---

## 16. Audio Direction

Audio carries most of the dread and most of the satisfaction.

- **Diegetic desk foley:** fax machine handshake screech, paper drag/flip, stamp thunk, shredder grind (cathartic), printer chatter, lamp buzz, rain, distant city, the wall clock's tick.
- **The gamble:** the accelerating roulette-click → resolve; a triumphant analog-synth swell for green, a klaxon + bass drop for red. Make EXECUTE feel like pulling a slot lever.
- **The phone:** the Broker's distorted, processed voice; a specific, dreaded ringtone for Brandt; a clicking on the line that means surveillance.
- **The net tightening:** as Heat rises, a low sub-bass drone fades in under everything; the rain gets heavier; the clock ticks louder. At the raid, everything cuts to silence — *then* the boots.
- **Adaptive music:** minimal during verification (focus), tense pads during trading, near-silent dread in endgame.

---

## 17. UI / UX (Diegetic-First)

- **No floating HUD where avoidable.** Money is a number on the terminal and physical cash chits; Heat is the desk thermometer; the debt clock is a sticky note; Focus is the wall clock + a small ink-level/coffee gauge.
- **Interaction = direct manipulation:** click-drag documents (per the dragging technique in `GODOT_PLAN.md`), drag tools onto documents, type into the registry/terminal, push physical sliders, smash the EXECUTE key.
- **Readability vs. immersion:** a togglable "clarity" layer (subtle outlines on interactive objects, optional plain-text overlay of fine print) for accessibility without breaking the fiction for purists.
- **Onboarding lives in the fiction:** the Rulebook *is* the tutorial; the Broker's first calls walk you through tools. No modal tutorial popups beyond a minimal first-time control prompt.

---

## 18. Content Scope

- **Core campaign:** ~30 Act I days + ~30 Act II/III days = **~60 authored/seeded days**, with procedural variation so no two runs are identical.
- **Data content needed:** ~40–60 fictional companies (name/ticker/logo/sector), a signature library (~20 executives), ~30 Rulebook rules with unlock days, a discrepancy generator covering the §4.3 taxonomy, ~8–12 named informants, **~20–24 upgrades across the four §8.3 categories**, **~6–10 multi-day tip-chain templates** (§4.7), ~12 scripted events, 6–7 endings, ~10 reassembly puzzle templates, and a **public-market simulation** (price-history series + a public-info feed of news/earnings/ratings) for an **upgrade-expandable** tradeable universe (§5.6).
- **MVP / vertical slice (for first playable):** Tier 1 only, 5 days, 3 document types, 5 discrepancy types, long + short orders, Heat + debt + bribes, 1 fail and 1 win ending. (This is the M1–M3 target in the Godot plan.)

---

## 19. Onboarding / First-Run Experience

Day 1 is a guided "loss → phone → first tip" sequence: the player makes one simple verification (an obvious ticker spoof), shreds it, then verifies a clean tip and places one tiny long, experiencing the full loop in ~5 minutes with the Broker narrating. Each new *tool*, *order type*, and *rule* is introduced one at a time over the first ~5 days. Stings are never introduced before the player has comfortably mastered clean verification.

---

## 20. Replayability & Scoring

- **Branching endings** + the (Heat, Trust) space reward replays for different conclusions.
- **Endless Desk** + **daily seed** for score-chasers.
- **Scenario challenges** as bite-sized skill tests.
- **A "case file" / stats screen** after each ending: total stolen, tips caught vs. missed, stings dodged, days survived, informants flipped — a darkly bureaucratic report card.

---

## 21. Risks & Open Questions

- **Forgery readability:** the single biggest risk. Tells must be discoverable without a guide yet not trivial. Mitigation: art/design co-ownership, generous Story mode, telegraph each tell type once before it matters.
- **RNG fairness perception:** even with §5.3, players may feel cheated by losses. Mitigation: surface confidence clearly *before* execution; show post-trade why an outcome landed (was it variance, bad intel, or your sizing?).
- **Pacing the three phases:** verification is cerebral, trading is hot — risk of whiplash or one phase dominating. Mitigation: Focus economy balances time-on-task; playtest the phase ratio early.
- **Difficulty cliff at stings:** introduce gently; tune sting subtlety per difficulty.
- **Scope:** 60 days of varied content is large. Mitigation: lean hard on the procedural generator (data-driven, §`GODOT_PLAN.md`) so authored content is templates, not handmade days.
- **Tone control:** must stay "tense thriller with gallows humor," not "wacky" or "preachy." Writing-led.

---

## 22. Appendix — Financial & Legal References

Used as *flavor and grounding* for documents, rules, and threats — not as a legal simulator. (Carried over and kept from the seed concept.)

- **Rule 10b-5, Securities Exchange Act of 1934** — the core anti-fraud / insider-trading rule (material omissions, deceit in connection with securities transactions). *(Source: U.S. SEC, "The Laws That Govern the Securities Industry.")* — flavors the regulator's letters and the "material fact" verification rules.
- **Regulation T (Reg T), Federal Reserve Board** — governs credit/margin a broker-dealer may extend. *(Source: Federal Reserve, Regulation T.)* — basis for the game's margin mechanics and interest penalties.
- **Pattern Day Trader (PDT) Rule, FINRA** — accounts under $25,000 face day-trade limits over a 5-day rolling window. *(Source: FINRA, Day-Trading Margin Requirements.)* — basis for early-game trade-frequency constraints, reinforcing the Focus economy in Act I, and the primary throttle on the regular-day-trading honest path (§5.6) while the account is small.

> **Disclaimer to ship with the game:** This is a work of fiction. Insider trading and securities fraud are serious crimes. Nothing here is financial, legal, or how-to-crime advice.

---

*End of GDD v1.0. Implementation plan: see `GODOT_PLAN.md`.*
