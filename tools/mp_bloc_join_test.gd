extends SceneTree

## FUT-49 §8 Stufe 3a over the wire — a THIRD human joins an existing pact, and the sitting member has to
## consent (AL-01a, AL-30a).
##
## Three peers, not two, because that is the smallest board on which the rule exists: with two players a
## bloc is a pair and "every member consents" is indistinguishable from "both signatories consent". The
## existing multiclient test drives two peers and therefore cannot see any of this.
##
## What only a networked run can show — `tools/bloc_join_test.gd` covers the same rule in-process:
##   * the negotiation REACHES a member that is not signing it (server-side personalisation, AL-30a) —
##     if it did not, the server would sit waiting for an approval the client was never offered
##   * `i_am_signatory` tells that member apart from the two signing
##   * the server does NOT form the pact on the two signatures alone, and DOES once the member consents
##
## Run: ./run_mp_test.sh blocjoin  — or directly against a running server on :7778:
##     godot --headless --script res://tools/mp_bloc_join_test.gd

const NAMES := ["ClientA", "ClientB", "ClientC"]

var _peers: Array[WebSocketPeer] = []
var _ids := [-1, -1, -1]
var _code := ""
var _phase := "connect"
var _joined := 0

# First pact A↔B, then C proposes to B and A must consent.
var _pact_ab := ""
var _join_negs := {}   # every negotiation id of the admission group
var _approved := {}                # "<peer>:<neg_id>" -> true, so each peer approves each offer once
var _member_saw_offer := false     # A saw C's negotiation although A signs nothing
var _member_flagged_consent := false  # ...as a negotiation of its own, with a group counter
var _member_approved := false
## ⚠ The invariant that carries this test: the NEWCOMER must not be in a pact while the sitting member has
## not consented. Getting this to actually BITE took two corrections, both caught by re-running the test
## against the old two-signature rule and seeing it still pass:
##   1. asserting on A's alliance count is vacuous — `_alliances_for(pid)` returns only the viewer's OWN
##      pacts, and A is never a party to B↔C, so A's count is 1 whatever the server does;
##   2. asserting the moment B and C had *sent* their approvals is a race — A's own scan set the flag
##      before C's post-formation snapshot arrived, so the window was closed before it could be observed.
## The barrier is now a RESOLVED TURN, which proves the server has processed both approvals.
var _violation := false
var _ended := {}
var _rounds := [0, 0, 0]
var _alliances_seen := [0, 0, 0]
var _log: Array[String] = []
var _t0 := Time.get_ticks_msec()
var _done := false


func _init() -> void:
	for i in range(3):
		_peers.append(WebSocketPeer.new())
	if _peers[0].connect_to_url("ws://127.0.0.1:7778") != OK:
		print("[bjoin] client A could not connect")
		quit(1)


func _process(_d: float) -> bool:
	for p in _peers:
		p.poll()
	if _phase == "connect" and _peers[0].get_ready_state() == WebSocketPeer.STATE_OPEN:
		_phase = "creating"
		_send(0, {"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"player_name": NAMES[0],
			# ⚠ FOUR slots, not three. With three players a bloc of three IS every active player, which
			# AL-01b forbids — the join would be refused for the right reason and the test would prove
			# nothing about consent. The fourth slot is an AI purely to keep the cap off.
			"settings": {"max_players": 4,
				"slots": [{"type": "human"}, {"type": "human"}, {"type": "human"},
					{"type": "ai", "tactic": Player.AiTactic.BALANCED}],
				"galaxy_size": "small", "victory": "dom60", "public": false, "diplomacy": true}})
	# B and C join as soon as their sockets are open and the code is known.
	if not _code.is_empty():
		for i in [1, 2]:
			if _ids[i] == -1 and _peers[i].get_ready_state() == WebSocketPeer.STATE_OPEN \
					and not _peers[i].has_meta("join_sent"):
				_peers[i].set_meta("join_sent", true)
				_send(i, {"type": "join_game", "protocol": ShipTypes.PROTOCOL_VERSION,
					"game_code": _code, "player_name": NAMES[i], "password": ""})
	for i in range(3):
		_drain(i)
	if not _done and Time.get_ticks_msec() - _t0 > 120000:
		_report(false, "timed out in phase " + _phase)
	return _done


func _send(idx: int, d: Dictionary) -> void:
	_peers[idx].send_text(JSON.stringify(d))


func _drain(idx: int) -> void:
	if _peers[idx].get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	while _peers[idx].get_available_packet_count() > 0:
		var msg = JSON.parse_string(_peers[idx].get_packet().get_string_from_utf8())
		if typeof(msg) == TYPE_DICTIONARY:
			_handle(msg, idx)


func _handle(msg: Dictionary, idx: int) -> void:
	match str(msg.get("type", "")):
		"error":
			_log.append("%s server error: %s" % [NAMES[idx], msg.get("message", "")])
		"game_joined":
			_ids[idx] = int(msg.get("player_id", -1))
			if idx == 0:
				_code = str(msg.get("game_code", ""))
				for i in [1, 2]:
					if _peers[i].connect_to_url("ws://127.0.0.1:7778") != OK:
						_report(false, "client %s could not connect" % NAMES[i])
			_joined += 1
			if _joined == 3:
				_log.append("all three joined as p%d/p%d/p%d" % [_ids[0], _ids[1], _ids[2]])
				_send(0, {"type": "start_game"})
		"game_started":
			if idx == 0:
				_phase = "pact_ab"
				# Step 1: A and B form an ordinary pact. Zero payments — no logistics to settle.
				_send(0, {"type": "alliance_negotiate", "target_id": _ids[1],
					"terms": {"notice_rounds": 1}})
				_log.append("A offers B a plain pact")
			_scan(msg.get("state", {}), idx)
		"game_state_update":
			_scan(msg.get("state", {}), idx)
		"turn_resolved":
			_rounds[idx] += 1
			_scan(msg.get("state", {}), idx)
			# The barrier has been crossed: the server has had a whole round to act on B's and C's
			# approvals. If it was going to form the pact without A, it already has.
			if _phase == "barrier" and _rounds[2] >= 1:
				_phase = "consent"
				_member_approved = true
				_log.append("round resolved, C still holds %d pact(s) — now A answers" % _alliances_seen[2])
				# If the newcomer is already in, the answer is settled and waiting only produces a
				# timeout, which says nothing about WHY. Report the violation instead.
				if _violation or _alliances_seen[2] > 0:
					_violation = true
					_finish()
					return
				for jn in _join_negs:
					_approve_once(0, jn)
		"alliance_event":
			_log.append("%s got '%s'" % [NAMES[idx], msg.get("event", "?")])


var _cand_bloc_for_b: int = -1   # ToDo #164


func _scan(state: Dictionary, idx: int) -> void:
	var actives: Array = state.get("alliances", []).filter(
		func(a): return str(a.get("status", "")) == "active")
	_alliances_seen[idx] = actives.size()
	# The invariant, checked on EVERY snapshot: while the join is in flight and the sitting member has not
	# consented, the newcomer must have no pact. This is what fails under the old two-signature rule.
	if _phase in ["join", "barrier"] and idx == 2 and not _member_approved and actives.size() > 0:
		_violation = true
		_log.append("⚠ C already holds a pact although A has not consented — the member is not being asked")

	# ⚠ ToDo #164 (protocol v12) — C is about to approach B, which is JOINING A's bloc. The offer form has
	# to be able to say so BEFORE the negotiation exists, and only the server can know it: the personalised
	# alliance shape drops player_a/player_b (AL-30/#56), so C cannot see the A↔B pact at all. The LLM has
	# been told this at its own option since #128; the human had a bare name list.
	if idx == 2 and _cand_bloc_for_b < 0 and _alliances_seen[0] >= 1:
		var cb: Dictionary = state.get("alliance_candidate_blocs", {})
		if cb.has(str(_ids[1])):
			_cand_bloc_for_b = int(cb[str(_ids[1])])
			_log.append("C sees that approaching B would bind %d players" % _cand_bloc_for_b)

	for neg in state.get("negotiations", []):
		var nid := str(neg.get("negotiation_id", ""))
		if nid.is_empty():
			continue
		if _phase == "pact_ab":
			_pact_ab = nid
			_approve_once(idx, nid)
		# ⚠ Not `== "join"`: the phase flips as soon as B and C have answered, and A's snapshot may well
		# arrive after that. Gating A's observation on the phase lost it entirely.
		# ⚠ Not `== "join"`: the phase flips as soon as B and C have answered, and A's snapshot may well
		# arrive after that. Gating A's observation on the phase lost it entirely.
		elif _phase in ["join", "barrier", "consent"]:
			_join_negs[nid] = true
			if idx == 0:
				# A is the sitting member. Under Stufe 3′a it is a PARTY: it has its own bilateral
				# negotiation with the newcomer, carrying a group counter > 1 that marks it as part of
				# an admission rather than a lone pact.
				if not _member_saw_offer:
					_member_saw_offer = true
					_member_flagged_consent = int(neg.get("group_total", 1)) > 1
					_log.append("A got its OWN negotiation with C, group %s of %s settled" % [
						neg.get("group_settled", "?"), neg.get("group_total", "?")])
				# A deliberately does not answer yet — see the barrier below.
			else:
				_approve_once(idx, nid)

	# Step 2: once the A↔B pact stands for everyone, C approaches B — which is joining A's bloc.
	if _phase == "pact_ab" and _alliances_seen[0] >= 1 and _alliances_seen[1] >= 1:
		_phase = "join"
		_send(2, {"type": "alliance_negotiate", "target_id": _ids[1],
			"terms": {"notice_rounds": 1}})
		_log.append("C offers B a pact — that is joining A's bloc")
		return

	# Barrier: once everyone EXCEPT the sitting member has answered, play a full round. A resolved turn is
	# proof the server processed those approvals — only then is "C is still out" an observation rather
	# than a race we happened to win.
	if _phase == "join" and _join_negs.size() >= 2 and _others_answered():
		_phase = "barrier"
		_log.append("B and C have both approved — resolving a full round before A answers")
		for i in range(3):
			_end_turn(i)

	# Done once C is in a pact too, i.e. the bloc admitted it.
	if _phase == "consent" and _member_approved and _alliances_seen[2] >= 1:
		_finish()


## Has everyone but the sitting member (A) answered every negotiation of the admission it is party to?
func _others_answered() -> bool:
	for nid in _join_negs:
		if not _approved.has("2:%s" % nid):
			return false          # the newcomer must have answered all of its own
	return _approved.has("1:%s" % _b_own_neg()) if not _b_own_neg().is_empty() else false


## The negotiation B is party to — the one C addressed. Empty until it has been seen.
func _b_own_neg() -> String:
	for nid in _join_negs:
		if _approved.has("1:%s" % nid):
			return nid
	return ""


func _end_turn(idx: int) -> void:
	var key := "%d:%d" % [idx, _rounds[idx]]
	if _ended.has(key):
		return
	_ended[key] = true
	_send(idx, {"type": "end_turn"})


func _approve_once(idx: int, nid: String) -> void:
	var key := "%d:%s" % [idx, nid]
	if _approved.has(key):
		return
	_approved[key] = true
	_send(idx, {"type": "alliance_approve", "negotiation_id": nid})


func _finish() -> void:
	var ok: bool = _member_saw_offer and _member_flagged_consent and not _violation \
		and _alliances_seen[2] >= 1
	# ToDo #164 — A, B and C: approaching B must be reported as binding three.
	if _cand_bloc_for_b != 3:
		ok = false
		_log.append("⚠ the offer form was told the pact would bind %d players, expected 3 (A, B, C) — "
			% _cand_bloc_for_b + "a human would commit to a three-way pact without being told there is "
			+ "a third party")
	_report(ok, "member got its own negotiation: %s (group counter > 1: %s), newcomer stayed OUT until it answered: %s, in afterwards: %s, candidate bloc reported: %d" % [
		_member_saw_offer, _member_flagged_consent, not _violation, _alliances_seen[2] >= 1,
		_cand_bloc_for_b])


func _report(ok: bool, detail: String) -> void:
	if _done:
		return
	for l in _log:
		print("[bjoin]   ", l)
	print("[bjoin] RESULT %s — bloc join over the wire — %s" % ["PASS" if ok else "FAIL", detail])
	_done = true
	quit(0 if ok else 1)
