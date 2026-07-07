class_name Validator
extends RefCounted

# Discrepancy IDs — used in TipRes.discrepancies array
const TICKER_SPOOF              = "TICKER_SPOOF"
const STALE_DATE                = "STALE_DATE"
const SIGNATURE_MISMATCH        = "SIGNATURE_MISMATCH"
const MISSING_UV                = "MISSING_UV"
const INTERNAL_CONTRADICTION    = "INTERNAL_CONTRADICTION"

# A tip dated more than this many trading days before today is stale (GDD §4.1/§4.3).
const FRESHNESS_WINDOW_DAYS: int = 2

# Words that imply a downward move; a "long" tip describing one is contradictory.
const _BEARISH_WORDS: PackedStringArray = ["recall", "crash", "plunge", "miss", "fraud", "lawsuit"]

# Derive the discrepancies that are actually checkable from the tip's data + the active
# day. Authored-only tells (missing UV watermark, signature mismatch — which need the
# physical document) stay in TipRes.discrepancies; check() unions both so the verdict is
# grounded in data, not just trusting the seeded array.
static func detect(tip: Resource, current_day: int) -> Array[String]:
	var found: Array[String] = []

	# Ticker spoof: the fax shows a ticker that doesn't match the registry record.
	if tip.display_ticker != "" and tip.company != null:
		if tip.display_ticker.to_upper() != tip.company.ticker.to_upper():
			found.append(TICKER_SPOOF)

	# Stale date: issued too long before today.
	if current_day - tip.issued_day > FRESHNESS_WINDOW_DAYS:
		found.append(STALE_DATE)

	# Unsigned memo: a legit tip always carries an executive signature block, revealed
	# under the UV lamp (Rulebook rule UV_SIGNATURE). No executive on file = forgery.
	if tip.executive == null:
		found.append(SIGNATURE_MISMATCH)

	# Internal contradiction: a "long" tip whose event describes bad news (or vice-versa).
	var lower := tip.event_text.to_lower()
	var bearish := false
	for w in _BEARISH_WORDS:
		if lower.contains(w):
			bearish = true
			break
	if bearish and tip.direction > 0:
		found.append(INTERNAL_CONTRADICTION)

	return found

# Union of authored + detected discrepancies (deduped).
static func discrepancies_of(tip: Resource, current_day: int) -> Array[String]:
	var all: Array[String] = []
	for d in tip.discrepancies:
		if d not in all:
			all.append(d)
	for d in detect(tip, current_day):
		if d not in all:
			all.append(d)
	return all

static func check(tip: Resource, player_action: String, current_day: int = 1) -> Dictionary:
	var found := discrepancies_of(tip, current_day)
	var is_forged = found.size() > 0 or tip.is_sting
	var result = {
		"action": player_action, "tip": tip, "correct": false,
		"outcome": "", "discrepancies": found,
	}

	if player_action == "APPROVE":
		if not is_forged:
			result.correct = true
			result.outcome = "LEGIT_APPROVED"
		elif tip.is_sting:
			result.outcome = "STING_APPROVED"
		else:
			result.outcome = "FORGERY_APPROVED"
	elif player_action == "SHRED":
		if is_forged:
			result.correct = true
			result.outcome = "FORGERY_SHREDDED"
		else:
			result.outcome = "LEGIT_SHREDDED"

	return result
