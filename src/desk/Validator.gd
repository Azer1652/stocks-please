class_name Validator
extends RefCounted

# Discrepancy IDs — used in TipRes.discrepancies array
const TICKER_SPOOF              = "TICKER_SPOOF"
const STALE_DATE                = "STALE_DATE"
const SIGNATURE_MISMATCH        = "SIGNATURE_MISMATCH"
const MISSING_UV                = "MISSING_UV"
const INTERNAL_CONTRADICTION    = "INTERNAL_CONTRADICTION"

static func check(tip: Resource, player_action: String) -> Dictionary:
	var is_forged = tip.discrepancies.size() > 0 or tip.is_sting
	var result = {"action": player_action, "tip": tip, "correct": false, "outcome": ""}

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
