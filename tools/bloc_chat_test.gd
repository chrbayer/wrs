extends SceneTree

## FUT-49 §7.12 / Stufe 3′e — the bloc chat room.
##
## The room has no membership list of its own: every bloc message carries a `recipients` snapshot of who
## was in the bloc when it was sent, and that one field implements both decisions from §7.12 —
##   * a player admitted LATER is not in the snapshot, so it sees no history;
##   * a player that LEAVES stays in the snapshots of what it already saw but appears in no new one.
##
## ⚠ AL-71 discipline is the point of the controls: a room that leaks is worse than no room, and the
## place it would leak is the LLM prompt, where an outsider's digest must never show a bloc line.
##
## Run:  godot --headless --script res://tools/bloc_chat_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_check_snapshot_defines_the_room()
	_check_digest_shows_members_and_hides_outsiders()
	var ok := _fails.is_empty()
	print("[chat] RESULT %s — the bloc room is its own recipients snapshot%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## Sending stamps the CURRENT bloc onto the message, so the room is defined at the moment of speaking.
func _check_snapshot_defines_the_room() -> void:
	var g = MainScript.new()
	g.player_count = 4
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "al_1", "player_a": 0, "player_b": 2, "status": "active"},
		{"id": "al_2", "player_a": 1, "player_b": 2, "status": "active"},
	]
	if g._bloc_members(0) != [0, 1, 2]:
		_fails.append("the bloc is %s, not [0,1,2]" % str(g._bloc_members(0)))
	if 3 in g._bloc_members(0):
		_fails.append("an outsider is inside the room")
	g.free()


## The prompt digest is where a leak would actually reach another player, so both directions are checked.
func _check_digest_shows_members_and_hides_outsiders() -> void:
	var msg := {"sender_id": 1, "recipient_id": ShipTypes.CHAT_RECIPIENT_BLOC,
		"recipients": [0, 1, 2], "text": "hold the southern line", "turn": 9}
	# A member that is NOT the sender must see it — the case a generic private-message filter drops.
	var seen_by_member := LlmPromptBuilder.chat_digest([msg], 0)
	if not "hold the southern line" in seen_by_member:
		_fails.append("a bloc member does not see a bloc message it did not send")
	if not "your bloc" in seen_by_member:
		_fails.append("the digest does not mark the message as addressed to the bloc")
	# The sender sees it too, or the room would look one-sided from the inside.
	if not "hold the southern line" in LlmPromptBuilder.chat_digest([msg], 1):
		_fails.append("the sender does not see its own bloc message")
	# ⚠ The control that matters: an outsider must see NOTHING.
	if "hold the southern line" in LlmPromptBuilder.chat_digest([msg], 3):
		_fails.append("AL-71 LEAK — an outsider sees the bloc's messages")
	# A player admitted later is not in the snapshot, so the same message stays invisible to it.
	var later := {"sender_id": 1, "recipient_id": ShipTypes.CHAT_RECIPIENT_BLOC,
		"recipients": [0, 1, 2, 3], "text": "welcome aboard", "turn": 12}
	var newcomer := LlmPromptBuilder.chat_digest([msg, later], 3)
	if "hold the southern line" in newcomer:
		_fails.append("a newcomer sees the room's history from before it joined")
	if not "welcome aboard" in newcomer:
		_fails.append("a newcomer sees nothing at all — the snapshot cuts too much")
