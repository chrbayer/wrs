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


## May these two even open a negotiation? Replaces the old blanket "either side is allied → no" (AL-01).
##
## Two things still block, for reasons that are not the old one:
##  - Already in the same bloc: a pact would add nothing, they are connected and already bound by AL-21.
##  - Either side is serving a NOTICE period: AL-23a says a terminating alliance still binds, so joining a
##    bloc mid-exit would drag the partner one is walking out on along with it.
static func may_negotiate(a: int, b: int, alliances: Array) -> bool:
	if a == b or a < 0 or b < 0:
		return false
	if b in bloc_members(a, alliances):
		return false
	for al in alliances:
		if str(al.get("status", "")) != "terminating":
			continue
		var pa: int = int(al.get("player_a", -1))
		var pb: int = int(al.get("player_b", -1))
		if pa == a or pb == a or pa == b or pb == b:
			return false
	return true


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
