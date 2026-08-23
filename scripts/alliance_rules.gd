class_name AllianceRules
extends RefCounted

## FUT-49 §8 Stufe 3a — who is in a bloc, who may negotiate with whom, and whose consent a new pact needs.
##
## ⚠ WHY THIS IS ITS OWN MODULE. The rule "at most one alliance per player" used to live in THREE places:
## main.gd (`_hotseat_alliance_negotiate`, SP + sim), game_session.gd (twice, MP human and MP AI) and — as
## a mirror — llm_prompt_builder.gd's `diplomacy_id_sets()`, which has to know what the engine will reject
## so it does not offer it. That split IS bug #45: the engine dropped the proposal with a silent `return`
## while the prompt kept offering the partner, so 96 % of 534 measured proposals died in a void and the
## model never learned. Three copies of one rule is a drift waiting to happen; there is now one copy.
##
## ⚠ SHAPE. Every function here takes the ENGINE shape of an alliance — `{player_a, player_b, status}`.
## The MP snapshot shape is personalised and DROPS player_a/player_b (AL-30, #56), so it cannot be used
## here. Clients get the derived answer from the server instead (`approvers` on the negotiation record).


## The bloc is the connected component of a player's non-dissolved alliances: A-B and B-C put A, B and C in
## one bloc. Always contains `player_id` itself, so an unallied player is a bloc of one.
##
## Deliberately DERIVED rather than stored. Keeping alliances pairwise and computing the bloc means the
## save format, the MP protocol, the diplomacy UI and the AL-71 fog filter all keep working untouched — a
## multi-member alliance record would have touched every one of them.
static func bloc_members(player_id: int, alliances: Array) -> Array:
	var members: Array = [player_id]
	var frontier: Array = [player_id]
	while not frontier.is_empty():
		var cur: int = frontier.pop_back()
		for al in alliances:
			if str(al.get("status", "")) == "dissolved":
				continue
			var pa: int = int(al.get("player_a", -1))
			var pb: int = int(al.get("player_b", -1))
			var other := -1
			if pa == cur:
				other = pb
			elif pb == cur:
				other = pa
			if other >= 0 and not other in members:
				members.append(other)
				frontier.append(other)
	members.sort()
	return members


## FUT-49 / ToDo #137 — the SHARED alliance analysis: how many fronts press this player, how much room
## is left to grow into, and where they stand.
##
## ⚠ It used to live in LlmPromptBuilder, which meant the heuristic AI had none of it. The prompt turned
## these figures into sentences for the model to weigh; the heuristic decided from "do I know an enemy?",
## a condition that is permanently true from the first scout onward. Both branches now read the SAME
## numbers — the prompt formats them, the heuristic thresholds them. This project's most repeated defect
## is a rule that exists in one path and is missing in the other (#45, #105, #114); sharing the source is
## the only fix that holds.
##
## ⚠ Deliberately the STATE, not the event. #120 converted the prompt side to events because a sentence
## repeated every turn stops being read — a saliency problem. The heuristic does not read, it computes,
## so "I stand on two fronts" is the right input for it, not "since this turn".
static func _pos(sys) -> Vector2:
	if sys is Dictionary:
		return sys.get("position", Vector2.ZERO)
	return sys.position


## Identity of a known system for counting purposes: its id when it has one, else its position.
static func _sys_key(sys) -> Variant:
	if sys is Dictionary:
		return sys.get("system_id", sys.get("position", Vector2.ZERO))
	return sys.system_id


static func front_situation(state: Dictionary) -> Dictionary:
	var pid: int = int(state.get("player_id", -1))
	var owned: Array = state.get("owned_systems", [])
	var known: Array = state.get("known_systems", [])
	var reach: float = UniverseGenerator.MAX_SYSTEM_DISTANCE
	var border: Dictionary = {}
	var free_ids: Dictionary = {}
	for sys in owned:
		var spos := _pos(sys)
		for k in known:
			var koid: int = int(k.get("owner_id", -1))
			if koid == pid:
				continue
			if spos.distance_to(_pos(k)) > reach:
				continue
			if koid < 0:
				# ⚠ ToDo #142 — DISTINCT systems, not (own, neutral) pairs. It counted a pair per owned
				# system, so "one free star left" read as three with three systems of my own. The `== 0`
				# test everything used until now could not tell the difference; a threshold can.
				free_ids[_sys_key(k)] = true
			else:
				if not border.has(koid):
					border[koid] = {}
				border[koid][sys] = true
	return {"border": border, "fronts": border.size(), "free_near": free_ids.size(),
		"dominance": float(state.get("own_dominance", -1.0))}


## FUT-49 / ToDo #158 — THE WINNING THRESHOLD, asked instead of restated.
##
## `main._victory_result()` decides the game with it, `_build_stats_victory()` prints it, the prompt quotes
## it to the model and the heuristic's hold clause thresholds on it. That was five copies of
## "0.75 if dom75 else 0.60", and one had already drifted: the heuristic hard-coded `0.6`, so under a dom75
## ruleset it believed a shared win was fifteen points closer than it was — and refused to leave a pact
## for it. Same shape as AL-79, one layer up: the copy that drifts is the one nobody looks at.
##
## 0.0 means the mode has no share threshold (conquest); callers read that as "there is nothing to say".
static func victory_share(victory_condition: String) -> float:
	match victory_condition:
		"dom60":
			return ShipTypes.VICTORY_SHARE_DOM60
		"dom75":
			return ShipTypes.VICTORY_SHARE_DOM75
		_:
			return 0.0


static func _prod(sys) -> float:
	if sys is Dictionary:
		return float(sys.get("production_rate", 0))
	return float(sys.production_rate)


## FUT-49 / ToDo #158 — what a GROUP of players holds towards the winning threshold, on the basis the
## victory rule actually uses, limited to what this player has seen.
##
## ⚠ THE BASIS IS THE WHOLE POINT, and both branches had it wrong in the same direction. `_victory_result`
## divides a player's PRODUCTION by the production of ALL systems — neutral and rebel included. Both AI
## copies counted SYSTEMS and divided by the player-owned ones alone, dropping every unclaimed star out of
## the denominator. On a small map that is 16 of 20 systems at turn 1, so a pair holding two of the four
## empire stars it could see read as "50 % of the way there" when its true share was nearer a tenth of the
## threshold. The prompt promised a payout that could not arrive (AL-81) and the heuristic's hold clause
## refused to leave a pact in order to protect it (AL-74).
##
## Neutral and rebel systems therefore count in the DENOMINATOR and never in the numerator: they are
## production nobody holds yet, which is exactly how the victory rule treats them.
##
## Fog-limited on purpose, and that bias is the honest one: what a player cannot see is missing from the
## denominator too, so the figure reads high for a player who has scouted little. The alternative is
## quoting a number from systems they have no right to know.
##
## Returns `{}` when nothing is visible. `pct`/`need` are whole percents; `count` is the group's system
## COUNT, which stays a count because the one caller that uses it states it as one.
static func bloc_share(state: Dictionary, group: Array) -> Dictionary:
	var pid: int = int(state.get("player_id", -1))
	var mine_counts: bool = pid in group
	var group_prod := 0.0
	var total_prod := 0.0
	var count := 0
	for sys in state.get("owned_systems", []):
		var p: float = _prod(sys)
		total_prod += p
		if mine_counts:
			group_prod += p
			count += 1
	# `known_systems` never contains the viewer's own systems (AiController builds it with
	# `sys.owner_id != player_id`), so nothing is counted twice.
	for k in state.get("known_systems", []):
		total_prod += _prod(k)
		var o: int = int(k.get("owner_id", -1)) if k is Dictionary else int(k.owner_id)
		if o >= 0 and o in group:
			group_prod += _prod(k)
			count += 1
	if total_prod <= 0.0:
		return {}
	return {
		"pct": int(round(100.0 * group_prod / total_prod)),
		"need": int(round(100.0 * victory_share(str(state.get("victory_condition", "conquest"))))),
		"count": count,
	}


## May these two even open a negotiation? Replaces the old blanket "either side is allied → no" (AL-01).
##
## Two things still block, for reasons that are not the old one:
##  - Already in the same bloc: a pact would add nothing, they are connected and already bound by AL-21.
##  - Either side is serving a NOTICE period: AL-23a says a terminating alliance still binds, so joining a
##    bloc mid-exit would drag the partner one is walking out on along with it.
## Is this player bound by any pact that still holds? A notice period counts (AL-23a binds until the
## alliance actually dissolves), so leaving does not free the slot early.
static func has_partner(p: int, alliances: Array) -> bool:
	for al in alliances:
		if not str(al.get("status", "")) in ["active", "terminating"]:
			continue
		if int(al.get("player_a", -1)) == p or int(al.get("player_b", -1)) == p:
			return true
	return false


## FUT-49 / ToDo #138 — WHY a negotiation is refused, as a token; "" means it is allowed.
##
## ⚠ Every one of these rejections used to be silent, and silence is how #45 happened: 97 % of 534
## proposals died on a `return` while the option list went on offering them. The reason is logged now, so
## an AI that proposes into a wall is visible in the game log instead of merely looking passive — and so a
## measurement can tell "the AI never tried" from "the AI tried and the rule said no".
##
## may_negotiate() is the boolean wrapper. Keeping ONE body means the two can never disagree, which is the
## same reason the rule is shared with the prompt and the engine in the first place.
static func negotiate_block_reason(a: int, b: int, alliances: Array, active_ids: Array,
		blocs: bool = true, allied_victory: bool = true, negotiations: Array = []) -> String:
	if a == b or a < 0 or b < 0:
		return "not_a_pair"
	# FUT-49 / ToDo #126 — with the bloc module off an alliance is strictly PAIRWISE: whoever already has
	# a partner has no room for a second. Everything else about a pact is unchanged (terms, notice period,
	# shared vision, shared win), so the toggle isolates exactly one question — does letting alliances GROW
	# make them a decision, or merely a bigger version of the same one? That is what FUT-49 Stufe 3 claims,
	# and until this switch existed there was nothing to claim it against.
	var a_bound: bool = has_partner(a, alliances)
	var b_bound: bool = has_partner(b, alliances)
	if not blocs:
		if a_bound or b_bound:
			return "pairwise_only"
	# ⚠ ToDo #138 — the MORE SPECIFIC reason first. Two members of one bloc are both bound, so the merger
	# rule below would answer "merger_barred" for a pair that is simply already allied — true but useless
	# to whoever reads the log.
	if b in bloc_members(a, alliances):
		return "same_bloc"
	# FUT-49 / ToDo #131 — a bloc GROWS by recruitment, never by merger: whoever applies must be free.
	#
	# ⚠ Measured before deciding (`docs/sim-runs/blocs5-al72`, corrected count): across nine bloc-arm games
	# there was exactly ONE bloc-to-bloc merge, against six single admissions. At four players the cap makes
	# a merge impossible outright; at five it fits through a single gap (2+2 = one short of everyone), and
	# the one that occurred produced a four-of-five shared win at T14 — formally under the cap, in effect
	# the "let us all win" button AL-01b exists to prevent.
	#
	# Against that: the cost of a merge is MULTIPLICATIVE. Admitting one player into a bloc of k needs k
	# bilateral negotiations; merging blocs of m and n needs m*n, all of which must settle together. And it
	# is the sole reason ToDo #103 existed at all — two notice periods meeting, with no principled way to
	# pick one. A free applicant brings none, so the question disappears rather than being answered.
	#
	# ⚠ The condition has to be about the APPLICANT, not about "one join at a time": a bloc member who
	# joins elsewhere drags their whole bloc along, which IS a merger. So both sides bound = refused.
	# Nothing becomes unreachable — a bloc can still dissolve and its members join singly. That costs turns,
	# which in a game about notice periods and commitment is the right price.
	if blocs and a_bound and b_bound:
		return "merger_barred"
	# ToDo #135 — the cap survives in ONE case: with shared victory OFF a bloc of every survivor is a dead
	# end, not an outcome. Nobody can win (the shared branch of _victory_result is gated on `allied`) and
	# AL-21 forbids allies from fighting, so the game would simply run out the clock. There is no decision
	# to put to anyone — "do you want to stay in?" would mean "do you want nobody to win?" — so the move is
	# barred rather than priced. Elimination can still bring the state about with nobody doing anything,
	# which _dissolve_total_bloc handles.
	if not allied_victory and active_ids.size() > 0 \
			and required_approvers(a, b, alliances).size() >= active_ids.size():
		return "total_bloc_without_shared_win"
	# ⚠ ToDo #132 — with shared victory ON the cap is GONE: a bloc could never hold every active player. Its
	# reason was sound (100 % of production meets any threshold the instant the pact is signed, so the game
	# would end as it began) but the remedy forbade the move instead of pricing it, and that cost more than
	# it saved: the endgame pact became impossible, the betrayal decision AL-69/LM-45 were built for could
	# never arise (#116), and at four players two disjoint pairs locked the bloc module out for the rest of
	# the game (#127). The price now sits on the WIN instead — SHARED_WIN_MIN_HOLD_TURNS, plus a
	# confirmation round once the bloc holds everyone — so the same move becomes a dilemma that each member
	# can defect from, rather than a rule nobody may test.
	# Stufe 3′c — bloc-wide, not just the two: a newcomer must not be forced into a pact with a departing
	# member for the remaining rounds, having negotiated with nobody about it.
	if bloc_under_notice(a, alliances) or bloc_under_notice(b, alliances):
		return "bloc_under_notice"
	# Stufe 3′b — one admission per bloc at a time. The callers check this separately (it must not block
	# the UPDATE of the very group that is open), so it is folded in here only when negotiations are
	# supplied — which is what makes the answer complete for a rejection.
	if not negotiations.is_empty():
		if bloc_busy(a, b, alliances, negotiations) or bloc_busy(b, a, alliances, negotiations):
			return "bloc_busy"
	return ""

## FUT-49 §8 Stufe 4 — WHAT AN OFFER CONSISTS OF, in one place.
##
## ⚠ The list used to be typed out in `same_terms`, in main.gd's negotiate path (three times: the offer,
## the flip and the blank), and in game_session's `_flip_terms`/`_blank_terms`. Adding `term_rounds` to
## five hand-written literals is the shape that produced #45 and AL-79 — the copy that is forgotten is
## the one nobody looks at, and here the forgotten copy would have silently dropped a negotiated term on
## its way through a bloc admission. One list, and every builder below derives from it.
const TERM_KEYS: Array = ["notice_rounds", "term_rounds",
	"pay_a_fighters", "pay_a_bombers", "pay_b_fighters", "pay_b_bombers"]

## FUT-49 / ToDo #144 — are these two term sets the same offer? Compared field by field over the keys
## that make up an offer, so an added key cannot silently make everything "changed".
static func same_terms(a: Dictionary, b: Dictionary) -> bool:
	for k in TERM_KEYS:
		if int(a.get(k, 0)) != int(b.get(k, 0)):
			return false
	return true


## The two contract NUMBERS clamped to what the rules allow, so a hand-typed offer, an LLM field and an
## MP message cannot mean different things. Term 0 is preserved as "unlimited" — that is what every pact
## from before Stufe 4 is, and old saves must keep meaning what they meant.
static func clamp_term(term: int) -> int:
	if term <= 0:
		return 0
	return clampi(term, ShipTypes.ALLIANCE_TERM_MIN, ShipTypes.ALLIANCE_TERM_MAX)


static func clamp_notice(notice: int) -> int:
	return clampi(notice, 1, 50)


## An offer stated from A's side. The only builder of a full term set; `blank_terms` and `flip_terms`
## work on what it produces.
## ⚠ `tel_a`/`tel_b` sind OPTIONAL, obwohl Vorgabewerte in diesem Projekt schon einmal eine vergessene
## Aufrufstelle versteckt haben (#155). Hier waeren es 23 Aufrufer in 7 Dateien, die meisten Tests, in
## denen Telemetrie keine Rolle spielt — der Riegel sitzt deshalb auf dem PFAD statt auf der Signatur:
## `pact_term_test` faehrt die echte Kette Angebot → Pakt und prueft, dass die Stufe ankommt.
static func make_terms(notice: int, term: int, a_f: int, a_b: int, b_f: int, b_b: int,
		tel_a: int = ShipTypes.TELEMETRY_UNSET,
		tel_b: int = ShipTypes.TELEMETRY_UNSET) -> Dictionary:
	return {
		"notice_rounds": clamp_notice(notice), "term_rounds": clamp_term(term),
		"pay_a_fighters": maxi(0, a_f), "pay_a_bombers": maxi(0, a_b),
		"pay_b_fighters": maxi(0, b_f), "pay_b_bombers": maxi(0, b_b),
		# FUT-49 Stufe 5: was A dem B gewaehrt und umgekehrt — EINSEITIG (§7.6 E2-i).
		# ⚠ `fat_pact` ueberschreibt AUCH genannte Stufen — sonst misst der Arm nichts. Gemessen: mit dem
		# Schalter nur auf der Vorgabe waren beide Arme bis auf die letzte Stelle identisch, weil AL-102
		# die Heuristik IMMER beide Stufen nennen laesst und `default_telemetry()` damit nie befragt wird.
		# Der Arm soll die alte WELT herstellen (jeder Pakt gibt volle Sicht), nicht nur die alte Vorgabe.
		"telemetry_a": _forced_or(tel_a), "telemetry_b": _forced_or(tel_b),
	}


## Eine Stufe, wie sie in den Vertrag geht — oder die alte Welt, wenn der Ablationsarm sie erzwingt.
static func _forced_or(v: int) -> int:
	if OS.get_environment("WRS_ABLATE").split(",").has("fat_pact"):
		return ShipTypes.TELEMETRY_LEGACY
	return clamp_telemetry(default_telemetry() if v == ShipTypes.TELEMETRY_UNSET else v)


static func clamp_telemetry(v: int) -> int:
	return clampi(v, ShipTypes.TELEMETRY_MIN, ShipTypes.TELEMETRY_MAX)


## FUT-49 §8 Stufe 5a als ABLATION statt als Vorgabe — und das ist der Unterschied zwischen messen und
## ausliefern.
##
## ⚠ Die Vorgabe auf 0 zu senken waere als ausgelieferter Zustand NICHT schluessig, solange weder KI noch
## UI die Stufe setzen koennen (5b/5d): dann verschwaende geteilte Sicht einfach aus dem Spiel, statt
## verhandelbar zu werden. Als Frage ist sie trotzdem richtig — "wie viel traegt die geteilte Sicht zum
## Wert eines Buendnisses bei?" —, und eine Frage misst man mit einem Schalter.
##
##     WRS_ABLATE=thin_pact
## FUT-49 Stufe 5a — der duenne Basis-Pakt ist jetzt der AUSGELIEFERTE Zustand, nicht mehr die Ablation.
##
## ⚠ Der Schalter ist damit UMGEDREHT: `WRS_ABLATE=fat_pact` stellt das alte Verhalten her (Sicht aus dem
## blossen Bestehen des Pakts), damit beide Arme weiter aus EINER Binary kommen (#174-Muster). Der alte
## Name `thin_pact` bleibt als Synonym stehen — er steht in den archivierten Laufskripten, und ein still
## wirkungsloser Ablationsschalter ist die Bauform, die hier schon einmal eine Aenderung als Nullbefund
## getarnt hat (#167).
##
## ⚠ Und die 200-Partien-Messung von damals traegt hier NICHT mehr: sie verglich Sicht gegen Blindheit.
## Jetzt gibt es einen Ersatz — Heuristik und LLM handeln die Stufe aus —, also ist es eine andere Frage.
static func default_telemetry() -> int:
	var abl: PackedStringArray = OS.get_environment("WRS_ABLATE").split(",")
	if abl.has("fat_pact"):
		return ShipTypes.TELEMETRY_LEGACY
	if abl.has("thin_pact"):
		return ShipTypes.TELEMETRY_MIN
	return ShipTypes.TELEMETRY_DEFAULT


## The same contract seen from the other side: payments swap, the two contract numbers do not — they
## bind both parties equally and have no direction.
static func flip_terms(t: Dictionary) -> Dictionary:
	# ⚠ Die Telemetriestufen tauschen MIT — sie sind einseitig wie die Zahlungen. Vergisst man sie hier,
	# gewaehrt die gespiegelte Sicht des Vertrags plötzlich die falsche Richtung, und zwar lautlos.
	return make_terms(int(t.get("notice_rounds", ShipTypes.ALLIANCE_NOTICE_MID)),
		int(t.get("term_rounds", 0)),
		int(t.get("pay_b_fighters", 0)), int(t.get("pay_b_bombers", 0)),
		int(t.get("pay_a_fighters", 0)), int(t.get("pay_a_bombers", 0)),
		int(t.get("telemetry_b", ShipTypes.TELEMETRY_LEGACY)),
		int(t.get("telemetry_a", ShipTypes.TELEMETRY_LEGACY)))


## What the OTHER pairs of an admission start from (Stufe 3′a): the bloc's two contract numbers, no
## payment — the proposer may not dictate what two other players pay each other.
static func blank_terms(notice: int, term: int) -> Dictionary:
	# FUT-49 Stufe 5a — ⚠ und fuer die Telemetrie AUSDRUECKLICH die Mindeststufe. Diese Funktion setzte
	# fuer Zahlungen 0 und sagte zur Sicht NICHTS, landete damit auf der Vorgabe und diktierte den beiden
	# anderen ausgerechnet die grosszuegigste Stufe — das Gegenteil ihrer eigenen Begruendung. Gemessen
	# waren das 5,1 % aller Pakte.
	return make_terms(notice, term, 0, 0, 0, 0, ShipTypes.TELEMETRY_MIN, ShipTypes.TELEMETRY_MIN)



## Boolean form of the rule. See negotiate_block_reason for the reasons.
static func may_negotiate(a: int, b: int, alliances: Array, active_ids: Array,
		blocs: bool = true, allied_victory: bool = true) -> bool:
	return negotiate_block_reason(a, b, alliances, active_ids, blocs, allied_victory).is_empty()


## Whose approval the pact needs: BOTH blocs in full, not just the two signatories. That is what "joining
## with the consent of every member" means, and it is what keeps the derived bloc sound — if C could ally
## with A alone while A is allied to B, C would sit inside B's bloc yet be free to attack B.
##
## The signatories are always in here, because a bloc contains its own member.
static func required_approvers(player_a: int, player_b: int, alliances: Array) -> Array:
	var out: Array = bloc_members(player_a, alliances)
	for m in bloc_members(player_b, alliances):
		if not m in out:
			out.append(m)
	out.sort()
	return out


## Everyone who still has to say yes. Empty means the pact may form.
static func pending_approvers(player_a: int, player_b: int, alliances: Array,
		approved_by: Array) -> Array:
	var out: Array = []
	for m in required_approvers(player_a, player_b, alliances):
		if not m in approved_by:
			out.append(m)
	return out


## Is this player one of the two signing, as opposed to a bloc member merely consenting? Only signatories
## pay ships and set logistics; consenting members just say yes.
static func is_signatory(player_id: int, player_a: int, player_b: int) -> bool:
	return player_id == player_a or player_id == player_b


## Does this player's bloc already hold every active player? Elimination can bring this about with nobody
## doing anything — a bloc of three among four is legal until the fourth falls — so the cap cannot be
## enforced at formation alone.
##
## When shared victory is ON this is harmless: the victory check runs first and the bloc simply wins
## together (provided its combined production clears the threshold; neutrals and rebels hold production
## too, so "everyone is allied" does not by itself mean 100 %). When shared victory is OFF it is a dead
## end — nobody can ever win, and AL-21 forbids the survivors from fighting — which is why such a bloc
## dissolves at once (AL-01b).
static func bloc_is_total(player_id: int, alliances: Array, active_ids: Array) -> bool:
	if active_ids.size() < 2:
		return false
	var members: Array = bloc_members(player_id, alliances)
	if members.size() < 2:
		return false
	for a in active_ids:
		if not a in members:
			return false
	return true


## The bloc as VICTORY sees it: only pacts that are `active`. AL-23a's exception — a pair must not be able
## to give notice, keep every battlefield benefit and still collect the joint win — applies to a bloc of
## any size, so the closure has to run on the narrower list rather than on all non-dissolved ones.
## FUT-49 / ToDo #132 — how long this bloc has stood, measured on its YOUNGEST active pact.
##
## The youngest and not the oldest, because admitting a member is what a bloc can do to itself in one
## turn: taking the oldest would let a long-standing pair absorb a third and win in the same breath, which
## is the move the hold exists to prevent. Returns -1 when the player is in no active pact at all.
## FUT-49 / ToDo #132 — is this bloc a complete CLIQUE of active pacts, every pair signed?
##
## ⚠ Found by a counter-check that produced nothing, which is how a vacuous assertion announces itself.
## "Terminating one pact vetoes the shared win" is only true of a PAIR: in a bloc of three, dropping 0-2
## leaves 0 and 2 connected through 1, so membership is unchanged and the win would still pay. But that
## state is precisely the inconsistency the clique model exists to prevent — 0 and 2 would sit in one bloc
## for victory while `_are_allied(0, 2)` is false, i.e. free to attack each other. So the win asks for the
## clique, not merely for connectivity, and `terminate` becomes a real veto at every bloc size.
static func bloc_is_clique(members: Array, alliances: Array) -> bool:
	if members.size() < 2:
		return false
	for i in range(members.size()):
		for j in range(i + 1, members.size()):
			var found := false
			for al in alliances:
				if str(al.get("status", "")) != "active":
					continue
				var a: int = int(al.get("player_a", -1))
				var b: int = int(al.get("player_b", -1))
				if (a == members[i] and b == members[j]) or (a == members[j] and b == members[i]):
					found = true
					break
			if not found:
				return false
	return true


static func bloc_age(player_id: int, alliances: Array, current_turn: int) -> int:
	var members: Array = intact_bloc_members(player_id, alliances)
	if members.size() < 2:
		return -1
	var youngest: int = 1 << 30
	for al in alliances:
		if str(al.get("status", "")) != "active":
			continue
		var a: int = int(al.get("player_a", -1))
		var b: int = int(al.get("player_b", -1))
		if not (a in members and b in members):
			continue
		youngest = mini(youngest, current_turn - int(al.get("formed_turn", current_turn)))
	return -1 if youngest == (1 << 30) else maxi(0, youngest)


static func intact_bloc_members(player_id: int, alliances: Array) -> Array:
	return bloc_members(player_id, alliances.filter(
		func(al): return str(al.get("status", "")) == "active"))


## FUT-49 §7.10 / Stufe 3′a — every pair that has to sign for this proposal to go through.
##
## A proposal between two players merges their blocs, and in a CLIQUE that means a pact between every
## cross pair: a lone joiner C approaching bloc {A,B} yields (C,A) and (C,B). The blocs are disjoint by
## construction, because may_negotiate() already refuses two members of the same one, so every cross pair
## really is new.
##
## ⚠ This replaces the consent model, where ONE pact formed and the other members merely said yes. That
## left A and C in one bloc for victory and for revolts while `_are_allied(A, C)` stayed false — they
## could attack each other. The clique closes it by construction rather than by a special case.
static func pairs_to_negotiate(a: int, b: int, alliances: Array) -> Array:
	var out: Array = []
	for x in bloc_members(a, alliances):
		for y in bloc_members(b, alliances):
			out.append([x, y] if x < y else [y, x])
	out.sort_custom(func(p, q): return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
	return out


## Is every negotiation of this group settled? A group forms ALL its pacts at once or none of them, so a
## single pair still haggling holds up the whole admission — which is what "unanimous" means here.
static func group_settled(group: Array) -> bool:
	if group.is_empty():
		return false
	for neg in group:
		var by: Array = neg.get("approved_by", [])
		if not int(neg.get("player_a", -1)) in by or not int(neg.get("player_b", -1)) in by:
			return false
	return true


## FUT-49 §7.10 / Stufe 3′b — is this bloc already busy with an admission?
##
## A bloc runs **one application at a time**: whoever applies first negotiates first, the next may only
## apply afterwards. Deliberately a SEPARATE question from may_negotiate(), which asks whether a pact is
## structurally legal — this one is pure queueing, and folding the two together would have meant passing
## the negotiation list into a function that has no business knowing about it.
##
## The queue is not tidiness. Two admissions running at once would each have been agreed against a bloc
## that did not yet contain the other's newcomer: every member would owe the second newcomer a bilateral
## pact nobody opened, and two groups each legal on their own could together breach the AL-01b cap.
## Serialising removes both without a single re-synchronisation rule.
##
## ⚠ Applies only from bloc size 2. Two unallied players keep today's behaviour of several parallel
## offers (AL-01's "multiple simultaneous negotiations are permitted") — there is no bloc to protect yet.
##
## `other` is the player being approached: the admission BETWEEN these two is not what makes the bloc
## busy, or re-proposing terms to the same partner would refuse itself.
static func bloc_busy(player_id: int, other: int, alliances: Array, negotiations: Array) -> bool:
	var mine: Array = bloc_members(player_id, alliances)
	if mine.size() < 2:
		return false
	var theirs: Array = bloc_members(other, alliances)
	for neg in negotiations:
		var na: int = int(neg.get("player_a", -1))
		var nb: int = int(neg.get("player_b", -1))
		var a_in: bool = na in mine or nb in mine
		if not a_in:
			continue
		# The pending admission between exactly these two blocs is the one being (re-)proposed.
		if (na in mine and nb in theirs) or (nb in mine and na in theirs):
			continue
		return true
	return false


## FUT-49 §7.10 / Stufe 3′c — the bloc's COMMON notice period, or -1 if this player has no pacts.
##
## Stored replicated in every pact rather than in a bloc record, so save format, MP protocol and the
## AL-71 filter stay untouched (the same reason the bloc itself is derived). They are equal by
## construction: an admission writes one value into all its pacts, and the plenum amendment (3′g) will
## rewrite all of them together. The maximum is taken defensively — if they ever diverged, the answer
## should be the most protective one rather than an arbitrary pick.
static func bloc_notice(player_id: int, alliances: Array) -> int:
	var best := -1
	for m in bloc_members(player_id, alliances):
		for al in alliances:
			if str(al.get("status", "")) == "dissolved":
				continue
			if int(al.get("player_a", -1)) == m or int(al.get("player_b", -1)) == m:
				best = maxi(best, int(al.get("notice_rounds", 0)))
	return best


## The notice period an admission between these two must carry.
##
## The newcomer TAKES OVER what the bloc already has; it may not make joining conditional on shortening
## it. Otherwise a third party would have cut A's protection against B — a term A never put up for
## negotiation. The applicant knows the figure before applying and can decline: informed consent, not
## coercion. Only when neither side has any pact does the proposer's own figure apply.
##
## ⚠ When two BLOCS merge and their periods differ, the LONGER one wins. §7.10's concern is protection
## being shortened without agreement, and the maximum is the only choice that shortens nobody's. It does
## bind the other side for longer than it agreed, which is a real cost — see ToDo #103, which asks
## whether bloc-to-bloc merges should be constrained further.
static func admission_notice(a: int, b: int, alliances: Array, proposed: int) -> int:
	var na: int = bloc_notice(a, alliances)
	var nb: int = bloc_notice(b, alliances)
	var established: int = maxi(na, nb)
	return established if established > 0 else clamp_notice(proposed)


## FUT-49 §3 / Stufe 4 — the turn this bloc's pacts END BY THEMSELVES; -1 = nothing, or unlimited.
##
## ⚠ Stored as an ABSOLUTE turn on the pact, while the negotiated term is a DURATION. That is not an
## inconsistency, it is what makes a bloc possible: two members who signed at turn 5 for 20 turns end at
## 25, and a newcomer at turn 15 taking over "20 turns" would end at 35 — the clique would then dissolve
## pairwise, leaving members allied for victory and free to attack each other, the exact inconsistency
## Stufe 3′ exists to prevent. A shared END is the only form a bloc-wide term can take.
##
## The EARLIEST is taken, unlike `bloc_notice`'s maximum, and the asymmetry is deliberate: a longer
## notice takes nothing from anyone (it only delays leaving), whereas a later expiry would bind a member
## past the point it agreed to — an obligation nobody consented to. Ending sooner returns them to
## freedom, which is the default state and always renewable.
static func bloc_expiry(player_id: int, alliances: Array) -> int:
	var best := -1
	for m in bloc_members(player_id, alliances):
		for al in alliances:
			if str(al.get("status", "")) == "dissolved":
				continue
			if int(al.get("player_a", -1)) != m and int(al.get("player_b", -1)) != m:
				continue
			var e: int = int(al.get("expires_turn", -1))
			if e < 0:
				continue
			best = e if best < 0 else mini(best, e)
	return best


## The turn a pact formed NOW between these two must expire; -1 = unlimited.
##
## Same shape as `admission_notice` and for the same reason: a newcomer takes over the bloc's date and
## cannot make joining conditional on a different one. Only between two players who hold no pact at all
## does the proposed duration apply, counted from the turn the pact actually forms.
static func admission_expiry(a: int, b: int, alliances: Array, current_turn: int, proposed_term: int) -> int:
	# `WRS_ABLATE=pact_term` restores the pre-Stufe-4 world in which no pact ever ends by itself, so the
	# measurement can separate the DATE from the varied numbers (`varied_terms`) with one binary.
	if AiController._ablated("pact_term"):
		return -1
	var ea: int = bloc_expiry(a, alliances)
	var eb: int = bloc_expiry(b, alliances)
	var established: int = -1
	if ea >= 0 and eb >= 0:
		established = mini(ea, eb)
	elif ea >= 0 or eb >= 0:
		established = maxi(ea, eb)
	if established >= 0:
		return established
	var term: int = clamp_term(proposed_term)
	return -1 if term <= 0 else current_turn + term


## FUT-49 §3 / Stufe 4 (AL-95) — THE TWO CONTRACT NUMBERS A PLAYER IN THIS POSITION WANTS.
##
## §3's whole claim is that these are the first genuinely COUNTER-PRICED terms in the game: the strong
## side wants a short pact it can walk out of cheaply (long enough to clear the others, short enough to
## still finish the partner itself), the weak side wants a long one it cannot be dropped from (long
## enough to reach the shared win before it becomes worth cashing). An axis where both sides want the
## same value is not a negotiation; this one is.
##
## `mine`/`theirs` are SYSTEM counts — the same measure `outgrows_me` (AL-84) uses, and the one victory
## is actually made of. Fleets swing every turn and cannot carry a decision that costs a notice period.
##
## ⚠ One bar for both directions, `ALLY_LEAD_BAR_ECONOMY` (1.6), and deliberately NOT graded per persona.
## The personas already differ in whether they seek a pact at all (`_can_use_diplomacy`, `_lead_bar`);
## grading this too would be inventing a preference no measurement supports, and it is the same bar the
## prompt's `TRAP-outgrown` verdict uses (AL-80) — the most tolerant of the three, so it only calls a
## side strong or weak where every character would agree. Anything between the two is MID, which is also
## what an offer with no term field means: the rest position is reachable without choosing it (§7.9).
static func proposed_contract(mine: int, theirs: int) -> Dictionary:
	var bar: float = ShipTypes.ALLY_LEAD_BAR_ECONOMY
	if mine > 0 and theirs > 0:
		var ratio: float = float(theirs) / float(mine)
		if ratio >= bar:      # they tower over me — I want to be tied in, and hard to drop
			return {"notice_rounds": ShipTypes.ALLIANCE_NOTICE_LONG,
				"term_rounds": ShipTypes.ALLIANCE_TERM_LONG}
		if ratio <= 1.0 / bar:  # I tower over them — I want my hands free again soon
			return {"notice_rounds": ShipTypes.ALLIANCE_NOTICE_SHORT,
				"term_rounds": ShipTypes.ALLIANCE_TERM_SHORT}
	return {"notice_rounds": ShipTypes.ALLIANCE_NOTICE_MID,
		"term_rounds": ShipTypes.ALLIANCE_TERM_MID}


## FUT-49 Stufe 5 — welche Telemetriestufe fordere ich, und welche gewaehre ich?
##
## Beide auf DERSELBEN Groessenachse wie `proposed_contract`, aber mit **entgegengesetzten Vorzeichen**:
## genau das macht daraus eine Verhandlung statt einer Formel.
##
##   FORDERN  haengt am Risiko. Wer kleiner ist, wird ueberfluegelt und merkt es ohne Sicht NICHT —
##            gemessen: `outgrows_me` faellt von 175 auf 31, wenn die Sicht fehlt
##            (`docs/sim-runs/thin-pact-102`). Fruehwarnung ist der Grund, Sicht zu kaufen.
##   GEWAEHREN haengt an der Preisgabe. Wer groesser ist, macht sich mit Sicht durchschaubar und
##            liefert dem Kleinen genau den Anlass, den Pakt zu verlassen. Also gibt der Grosse wenig.
##
## ⚠ Bewusst NICHT symmetrisch zu `proposed_contract`: dort will der Kleine LANG gebunden sein, hier
## will er VIEL sehen — beides folgt aus derselben Lage, aber es sind zwei verschiedene Waren. Wer sie
## gleichsetzt, bekommt eine Achse, die nichts Neues verhandelt (§7.6s Begruendung gegen zwei Achsen).
static func proposed_telemetry(mine: int, theirs: int, ignorance: float, exposed: bool) -> Dictionary:
	# `WRS_ABLATE=size_telemetry` stellt die alte, groessengesteuerte Regel her — beide Arme aus EINER
	# Binary (#174-Muster).
	if OS.get_environment("WRS_ABLATE").split(",").has("size_telemetry"):
		return _telemetry_by_size(mine, theirs)
	# FORDERN <- Unkenntnis. Fuer Sicht auf einen Partner zu zahlen, den ich ohnehin vollstaendig sehe,
	# ist sinnlos; blind gegenueber einem Partner zu sein ist genau der Fall, fuer den es die Stufe gibt.
	var demand: int = ShipTypes.TELEMETRY_MIN + 1
	if ignorance >= ShipTypes.TELEMETRY_BLIND_BAR:
		demand = ShipTypes.TELEMETRY_MAX
	elif ignorance >= ShipTypes.TELEMETRY_PARTIAL_BAR:
		demand = ShipTypes.TELEMETRY_LIVE
	# GEWAEHREN <- was mich Preisgabe kostet. Wer Kraefte fuer einen Angriff sammelt, macht sich durch
	# Einsicht angreifbar; wer das nicht tut, gibt billig — und kann damit Laufzeit kaufen (AL-107).
	var grant: int = ShipTypes.TELEMETRY_MIN if exposed else ShipTypes.TELEMETRY_LIVE
	return {"demand": demand, "grant": grant}


## Die alte Regel: BEIDE Richtungen aus der Groessenquote. ⚠ Damit war die Telemetrie keine zweite
## Achse, sondern eine Umbenennung der ersten — `proposed_contract` hat denselben einen Eingang, und es
## gab ueberhaupt nur DREI moegliche Kombinationen der vier Zahlen. §7.6s Begruendung ("Zeit gegen
## Exposition") traf auf diese Fassung nicht zu. Bleibt als Ablationsarm.
static func _telemetry_by_size(mine: int, theirs: int) -> Dictionary:
	var bar: float = ShipTypes.ALLY_LEAD_BAR_ECONOMY
	if mine > 0 and theirs > 0:
		var ratio: float = float(theirs) / float(mine)
		if ratio >= bar:
			return {"demand": ShipTypes.TELEMETRY_MAX, "grant": ShipTypes.TELEMETRY_LIVE}
		if ratio <= 1.0 / bar:
			return {"demand": ShipTypes.TELEMETRY_MIN + 1, "grant": ShipTypes.TELEMETRY_MIN}
	return {"demand": ShipTypes.TELEMETRY_LIVE, "grant": ShipTypes.TELEMETRY_LIVE - 1}


## Has this pact reached its own end? Unlimited pacts (`expires_turn` < 0, which is every pact from
## before Stufe 4 and every save written then) never do.
##
## ⚠ Asked of ANY non-dissolved pact, `terminating` included: whichever comes first ends it. A notice
## period cannot carry a pact past its own expiry — it is a delay on leaving, not an extension.
static func pact_expired(al: Dictionary, current_turn: int) -> bool:
	if str(al.get("status", "")) == "dissolved":
		return false
	var e: int = int(al.get("expires_turn", -1))
	return e >= 0 and current_turn >= e


## Is anybody in either bloc serving a notice period? Then no admission (AL-23a, extended to the bloc).
##
## A newcomer would otherwise be forced into a pact with the departing member for the remaining rounds —
## one it never negotiated with anyone. In a clique the pairwise check would already catch it, since every
## member holds a pact with the leaver; this states it bloc-wide so the rule does not silently depend on
## that invariant.
static func bloc_under_notice(player_id: int, alliances: Array) -> bool:
	var members: Array = bloc_members(player_id, alliances)
	for al in alliances:
		if str(al.get("status", "")) != "terminating":
			continue
		if int(al.get("player_a", -1)) in members or int(al.get("player_b", -1)) in members:
			return true
	return false


## FUT-49 §7.10 / Stufe 3′f+3′g — who must agree to a bloc MOTION.
##
## Two collective acts share one shape — one proposal, N approvals — so they share one mechanism:
##   `expel`  the bloc throws a member out. Everyone EXCEPT the target votes; the target has no say in
##            its own expulsion, which is the whole point of the act.
##   `notice` the bloc changes its common notice period (AL-01d). Everyone votes, the target field unused.
##
## Only the member's own departure is unilateral (AL-22a); everything the bloc does to somebody needs
## unanimity, for as long as the bloc exists.
static func motion_approvers(kind: String, target: int, player_id: int, alliances: Array) -> Array:
	var out: Array = []
	for m in bloc_members(player_id, alliances):
		if kind == "expel" and m == target:
			continue
		out.append(m)
	out.sort()
	return out


## Is this motion carried? Empty bloc or a single member means no — there is nothing collective about it.
static func motion_carried(kind: String, target: int, player_id: int, alliances: Array,
		approved_by: Array) -> bool:
	var need: Array = motion_approvers(kind, target, player_id, alliances)
	if need.size() < 2:
		return false
	for m in need:
		if not m in approved_by:
			return false
	return true
