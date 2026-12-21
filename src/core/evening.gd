class_name Evening
## Night messages, dilemmas and the offers that end the game. Text and consequences together, so each
## call can be read top to bottom.

## Money made so far (cash plus what is paid off). Simulated runs that clear the debt usually stand well above this by then.
const PACE := {8: 80_000.0, 17: 300_000.0}


static func _m(from: String, text: Array, id := "", choices: Array = []) -> Dictionary:
	var m := {"from": from, "text": text, "id": id}
	if not choices.is_empty(): m.choices = choices
	return m


static func _c(id: String, label: String) -> Dictionary:
	return {"id": id, "label": label}


## Everything the phone has to say tonight. May set Game.ending.
static func begin_night() -> Array:
	var g := Game
	var out: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash([g.run_seed, g.day, "night"])
	if g.flags.get("leaving", false):
		if g.last_insider_day == g.day and g.day > int(g.flags.get("leave_from", 0)):
			g.flags.leaving = false
			out.append(_m("BROKER", ["I saw today's trades.", "I knew you'd be back. They always are."]))
		else:
			g.flags.quiet_days = int(g.flags.get("quiet_days", 0)) + 1
			if g.flags.quiet_days >= 3 and g.heat <= 25.0:
				g.finish("quiet")
				return []
			out.append(_m("BROKER", ["Day %d of your little holiday." % g.flags.quiet_days, "The fax still works. I am just saying."] if g.flags.quiet_days < 3 else ["You can stop trading. You cannot stop them reading.", "Come back while there is a you to come back."]))
	if g.path == "straight":
		_straight(out, r)
		return out
	if g.flags.get("fresh_act2", false):
		g.flags.fresh_act2 = false
		out.append(_m("BRANDT", ["The board has its two million back.", "You may keep the desk. Try not to look so pleased."]))
		out.append(_m("BROKER", ["Paid in full. Look at you.", "That was their money. Now we make yours. Fifty million, and I put you somewhere warm.", "You will need shell companies. And you should know a grand jury sits on %s." % Cal.short(g.flags.jury)],
			"act2", [_c("stay", "I'm listening"), _c("leave", "I'm out")]))
		return out
	_story(out)
	if g.heat >= Heat.LETTER and not g.flags.has("letter"):
		g.flags.letter = true
		out.append(_m("202-0100", ["This is a courtesy call from the Enforcement Division.", "Your account appears in a routine sample. There is no need to do anything.", "Most people find they want to."]))
	if g.heat >= Heat.AUDIT and g.day - int(g.flags.get("audit_day", -9)) >= 6:
		g.flags.audit_day = g.day
		out.append(_m("202-0100", ["Agent Doyle, Enforcement. We would like your trading records by morning. All of them."],
			"audit", [_c("comply", "Send them everything"), _c("lose", "Lose a few pages"), _c("refuse", "Refuse")]))
	elif g.heat >= 60.0 and g.evidence >= 3 and g.day - int(g.flags.get("wire_day", -9)) >= 4:
		g.flags.wire_day = g.day
		out.append(_m("202-0100", ["Doyle again. Off the record.", "You are not who I want. Your friend with the fax machine is.", "You have kept some of his paper. Wear a wire, hand it over, and you do not go to prison. You also never trade again."],
			"wire", [_c("yes", "Tell me where to stand"), _c("no", "Wrong number")]))
	elif out.size() < 2 and g.day > 3 and r.randf() < 0.5:
		_dilemma(out, r)
	if g.act == 2 and g.cash >= g.KINGPIN and "shell" in g.owned:
		out.append(_m("BROKER", ["Fifty million. I have the account numbers. There is a car outside and the driver does not talk.", "Say the word."],
			"kingpin", [_c("go", "Wire it all"), _c("wait", "One more day")]))
	if out.is_empty(): out.append(_broker_mood(r))
	return out


static func _story(out: Array) -> void:
	var g := Game
	match g.day:
		1:
			out.append(_m("BROKER", ["First day done. You read, you check, you bet, you pay. That is all there is.", "Some paper tomorrow will be old. News goes off faster than fish. Two days, no more."]))
			out.append(_m("BRANDT", ["It's Marcus. Two million by %s. I am not a monster. I am simply next to be asked." % Cal.short(g.deadline)]))
		2: out.append(_m("BROKER", ["From tomorrow each tip comes with a company memo. Read it. If the memo cries and the fax cheers, someone is lying to you.", "Bad news pays as well as good. Bet on the fall."]))
		3: out.append(_m("BROKER", ["Somebody is signing memos who should not be. The Registry has specimens under OFFICERS.", "Check the hand. Check they still work there."]))
		4: out.append(_m("BROKER", ["We are being impersonated. Flattering.", "Every source has one number. It is in your book, under CONTACTS."]))
		5: out.append(_m("BROKER", ["New week. Forgers are using old letterhead. Compare the address and the emblem."]))
		7: out.append(_m("BROKER", ["I have left a lamp in your drawer. Real memos glow with their sector's mark. The marks are in your book."]))
		9: out.append(_m("BROKER", ["Listen carefully. The Enforcement Division has started sending us paper of their own.", "Trade on one and they will have watched you do it. Their seal shows under the lamp. Their numbers start 202."]))
		10: out.append(_m("BRANDT", ["The board is asking questions. I need a gesture. Get the debt under $1,900,000 by %s." % Cal.short(15), "Otherwise I cannot hold the date, and you lose three days."]))
		11: out.append(_m("BROKER", ["Last trick I have for you. The line under a signature is not a line. Use the loupe.", "It should say the ticker, over and over."]))
		13: out.append(_m("BROKER", ["Some packets will carry figures now. Add them up. Criminals never do."]))
		15:
			if g.act == 1:
				if g.debt > 1_900_000.0:
					g.deadline -= 3
					out.append(_m("BRANDT", ["I asked for one thing.", "It is %s now. Do not call me." % Cal.short(g.deadline)]))
				else: out.append(_m("BRANDT", ["The board has seen your payment. They have stopped using the word 'police'. The date stands."]))
			out.append(_m("BROKER", ["Some of what we get now comes out of bins. Torn. Piece it together on the desk before you judge it."]))
	if g.act == 1 and PACE.has(g.day) and g.cash + g.TERMS.syndicate.debt - g.debt < PACE[g.day]:
		out.append(_m("BROKER", ["I have done your sums. At this speed you will be a very careful man who still owes it.",
			"When a packet is clean, lean on it." + ("" if g.max_leverage() >= 5.0 else " The margin desk is in the classifieds. It lends five for one."),
			"When it is only probably clean, do not."]))
	if g.act == 1 and g.deadline - g.day == 5:
		out.append(_m("BRANDT", ["Five days. %s outstanding. I have had your nameplate unscrewed, to save time." % Cal.money(g.debt)]))


static func _broker_mood(r: RandomNumberGenerator) -> Dictionary:
	var g := Game
	var lines: Array
	if g.heat >= Heat.WATCHED: lines = ["There is a van outside your building. It has been selling ice cream since Tuesday. It is raining.", "Your line clicks. Did you know your line clicks?", "Stop trading on tips for a day. Lose some money. Look stupid. It suits you."]
	elif g.trust < 20.0: lines = ["You shred like a man paid by the page.", "I have other analysts. They have better eyes.", "My sources are asking why they bother."]
	elif g.trust >= 70.0: lines = ["You have the best eyes I have ever hired.", "I may stop calling you 'the analyst'.", "People are asking who my new one is. I tell them nobody."]
	elif last_day_good(): lines = ["A tidy day. Tidy days add up.", "Good. Eat something.", "The money is not yours until you have stopped being afraid of it."]
	else: lines = ["Tomorrow. Same fax, same rain.", "Not every day is a day.", "Sleep. The market does not, but you should."]
	return _m("BROKER", [lines[r.randi() % lines.size()]])


static func last_day_good() -> bool:
	return Game.cash > Game.day_start_cash


static func _dilemma(out: Array, r: RandomNumberGenerator) -> void:
	var g := Game
	var pool := ["double", "rival", "coat", "clicking"]
	if g.flags.has("coat"): pool.erase("coat")
	if g.day < 6: pool.erase("rival")
	if g.heat < 35.0: pool.erase("clicking")
	if g.day - int(g.flags.get("rival_day", -9)) < 10: pool.erase("rival")
	if pool.is_empty(): return
	match pool[r.randi() % pool.size()]:
		"double":
			var s: String = g.sources[r.randi() % g.sources.size()]
			var ask := snappedf(maxf(1500.0, g.cash * 0.05), 100.0)
			g.flags.double = {"source": s, "ask": ask}
			out.append(_m(s, ["We need to talk about what I'm worth.", "%s, tonight. Or I ring a number that begins 202." % Cal.money(ask)], "double", [_c("pay", "Pay %s" % Cal.cash(ask)), _c("refuse", "Call their bluff")]))
		"rival":
			g.flags.rival_day = g.day
			out.append(_m("BROKER", ["A man on your fourth floor, Tomas, is trading suspiciously like you. He is sloppy.", "Enforcement would love a name. You could give them his. Or I could bring him in."],
				"rival", [_c("burn", "Give them Tomas"), _c("share", "Bring him in"), _c("ignore", "Leave him be")]))
		"coat":
			g.flags.coat = true
			out.append(_m("MUTT", ["its me from the bins. this is a payphone", "its cold. not asking. well. asking. a coat is 200"], "coat", [_c("yes", "Buy the coat"), _c("no", "Hang up")]))
		"clicking":
			out.append(_m("UNKNOWN", ["...", "*click*", "..."]))


static func _straight(out: Array, r: RandomNumberGenerator) -> void:
	var g := Game
	match g.day:
		1: out.append(_m("BRANDT", ["You came to me and told the truth. Nobody has ever done that. HR had to look up the form.", "Four hundred thousand, by %s. Read the paper. Trade like a citizen." % Cal.short(g.deadline)]))
		4: out.append(_m("UNKNOWN", ["You left a phone on the mat. I left it there again.", "No hurry."], "tempt", [_c("no", "Take the battery out"), _c("yes", "Pick up")]))
		10: out.append(_m("BRANDT", ["Compliance looked at your trades. They said they were 'fine'. I have never seen them write that."]))
		18: out.append(_m("BRANDT", ["You know, half this floor thinks you're up to something. It's the lack of it that frightens them."]))
	if g.deadline - g.day == 5: out.append(_m("BRANDT", ["Five days. %s to go. I find I am rooting for you. It is unpleasant." % Cal.money(g.debt)]))
	if out.is_empty():
		var lines := ["Paper says rain. I'd buy umbrellas.", "The address in the story is usually the story. Check the Registry.", "Slow is a speed.", "Everything in the paper is already half in the price. The other half is yours."]
		out.append(_m("BRANDT", [lines[r.randi() % lines.size()]]))


## Apply an answer; returns the reply lines.
static func choose(id: String, c: String) -> Array:
	var g := Game
	var r := RandomNumberGenerator.new()
	r.seed = hash([g.run_seed, g.day, id])
	match id + ":" + c:
		"act2:stay": return ["Good. Bigger paper from tomorrow. Bring a bigger wallet."]
		"act2:leave":
			g.flags.leaving = true
			g.flags.quiet_days = 0
			g.flags.leave_from = g.day
			g.trust = maxf(0.0, g.trust - 20.0)
			return ["Nobody is out.", "But fine. Three days without touching one of my tips, and quiet enough that Doyle is bored of you. Then I will believe it."]
		"audit:comply":
			var fine := snappedf(clampf(g.cash * 0.06, 1500.0, 400000.0), 100.0)
			fine = minf(fine, maxf(0.0, g.cash - 3000.0))
			g.cash -= fine
			g.heat = maxf(0.0, g.heat - 14.0)
			return ["Received. There is a late filing penalty of %s." % Cal.money(fine), "Thank you for being so organised."]
		"audit:lose":
			if r.randf() < (0.78 if "vanya" in g.owned else 0.5):
				g.heat = maxf(0.0, g.heat - 22.0)
				return ["A flood. In a filing cabinet. On the ninth floor.", "Very well. We will work from what is left."]
			g.heat += 11.0
			return ["We already had copies. We were interested to see which ones you would lose."]
		"audit:refuse":
			g.heat += 6.0
			return ["As you like. I will put you down as 'declined'."]
		"wire:yes":
			g.finish("whistleblower")
			return []
		"wire:no": return ["The offer keeps. You might not."]
		"kingpin:go":
			g.finish("kingpin")
			return []
		"kingpin:wait": return ["One more. It is always one more."]
		"double:pay":
			if g.cash - g.flags.double.ask < 2500.0:
				g.grudges[g.flags.double.source] = int(g.grudges.get(g.flags.double.source, 0)) + 1
				return ["You don't have it, do you? Oh, that's sad. That's worse."]
			g.cash -= g.flags.double.ask
			g.grudges[g.flags.double.source] = 0
			return ["Pleasure. As you were."]
		"double:refuse":
			if r.randf() < 0.5:
				g.grudges[g.flags.double.source] = int(g.grudges.get(g.flags.double.source, 0)) + 1
				g.heat += 7.0
				return ["Then I hope you like the number they give you."]
			return ["...", "Worth a try. See you on the fax."]
		"rival:burn":
			g.heat = maxf(0.0, g.heat - 16.0)
			g.trust = maxf(0.0, g.trust - 6.0)
			g.flags.burned_tomas = true
			return ["Done. They took him out through the lobby. He looked up at your window."]
		"rival:share":
			g.trust = minf(100.0, g.trust + 7.0)
			g.heat += 5.0
			return ["Generous. Two of you now. Twice the eyes, twice the footprints."]
		"rival:ignore": return ["Hm. Mercy, or laziness. I will put it down as one of them."]
		"coat:yes":
			g.cash -= 200.0
			g.grudges.MUTT = 0
			g.flags.kind = true
			g.trust = minf(100.0, g.trust + 2.0)
			return ["it has a hood", "ill keep an eye on the bins for you. the good bins"]
		"coat:no": return ["*click*"]
		"tempt:no": return ["Suit yourself. It rains on everyone the same."]
		"tempt:yes":
			g.path = "syndicate"
			return ["There you are.", "Check the fax in the morning."]
	return []
