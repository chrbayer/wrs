extends SceneTree

## MP + LLM long-run OBSERVATION (ToDo #5, remaining part) — NOT a pass/fail test.
##     godot --headless --script res://tools/mp_llm_observe.gd [-- --rounds=N]
##
## One human client + three LLM AI players (distinct personas) on a real headless server, played for many
## rounds under REAL inference (needs :8001 decisions + optionally :8002 chat reachable on the server).
## The point is to watch that MP + LLM behaves sanely over a long game with chat and diplomacy live — the
## one part of #5 that is observation, not assertion. It prints a running log of what the LLMs SAY and the
## alliances that form, then a summary. It exits 0 unless the run itself broke (connection/stall).
##
## IMPORTANT vantage point: a human CLIENT sees only chat addressed to it or broadcast, and only alliances
## it is a party to (CH-21 / AL-28). AI↔AI private chat and pacts are invisible from here. So the verdict is
## read from the SERVER SIDE after the run — the game's save file (full alliances + chat_history) and
## llm_eval.jsonl (per-LLM decisions: fallbacks, chat, diplomacy) — NOT from what this client received.

var _ws: WebSocketPeer
var _my_id := -1
var _code := ""
var _phase := "connect"
var _round := 0
var _max_rounds := 25
var _eliminated := false
var _game_over := false
var _t0 := Time.get_ticks_msec()
var _last_progress := Time.get_ticks_msec()
var _seen_chat := {}         # "sender→recip:text" → true (dedupe across repeated state deliveries)
var _chat_count := 0
var _alliances_seen := {}    # "a+b" → status
var _persona := {}           # player_id → persona/name
var _done := false

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rounds="):
			_max_rounds = int(a.substr("--rounds=".length()))
	print("[obs] observing an MP+LLM game for up to %d rounds" % _max_rounds)
	_ws = WebSocketPeer.new()
	if _ws.connect_to_url("ws://127.0.0.1:7778") != OK:
		print("[obs] connect failed"); quit(1)

func _process(_d: float) -> bool:
	_ws.poll()
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and _phase == "connect":
		_phase = "creating"
		_ws.send_text(JSON.stringify({
			"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"player_name": "Observer",
			"settings": {"max_players": 4,
				"slots": [{"type": "human"},
					{"type": "ai", "tactic": Player.AiTactic.LLM, "persona": "warlord"},
					{"type": "ai", "tactic": Player.AiTactic.LLM, "persona": "merchant"},
					{"type": "ai", "tactic": Player.AiTactic.LLM, "persona": "opportunist"}],
				"galaxy_size": "medium", "victory": "dom60", "public": false, "diplomacy": true}}))
		print("[obs] created 1 human + 3 LLM (warlord / merchant / opportunist), medium map")
	while _ws.get_available_packet_count() > 0:
		var msg = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(msg) == TYPE_DICTIONARY:
			_handle(msg)
	# Stall guard: LLM turns are slow (~10 s each × 3 players), so allow a generous gap between rounds,
	# but bail if nothing advances for a long stretch (e.g. the server wedged waiting on an eliminated human).
	if not _done and Time.get_ticks_msec() - _last_progress > 180000:
		print("[obs] no progress for 180 s — stopping (last round %d, eliminated=%s)" % [_round, _eliminated])
		_summary()
	if not _done and Time.get_ticks_msec() - _t0 > 1500000:  # 25 min absolute cap
		print("[obs] absolute time cap reached")
		_summary()
	return _done

func _handle(msg: Dictionary) -> void:
	match str(msg.get("type", "")):
		"error":
			print("[obs] server error: ", msg.get("message", ""))
		"game_joined":
			_my_id = int(msg.get("player_id", -1))
			_code = str(msg.get("game_code", ""))
			print("[obs] game code %s" % _code)
			_ws.send_text(JSON.stringify({"type": "start_game"}))
		"game_started":
			_scan(msg.get("state", {}))
			print("[obs] game started; I am p%d" % _my_id)
			_ws.send_text(JSON.stringify({"type": "end_turn"}))
		"chat_message":
			_note_chat(int(msg.get("sender_id", -1)), int(msg.get("recipient_id", -1)),
				str(msg.get("sender_name", "?")), str(msg.get("text", "")))
		"alliance_event":
			print("[obs]   [alliance] %s (partner p%s)" % [msg.get("event", "?"), msg.get("partner_id", "?")])
		"turn_resolved":
			_round += 1
			_last_progress = Time.get_ticks_msec()
			if bool(msg.get("eliminated", false)) and not _eliminated:
				_eliminated = true
				print("[obs] --- I was eliminated at round %d; observing the AIs from here ---" % _round)
			_scan(msg.get("state", {}))
			if _round % 5 == 0:
				print("[obs] round %d — chat seen so far: %d, alliances: %d" % [
					_round, _chat_count, _alliances_seen.size()])
			if _round >= _max_rounds:
				_summary()
			else:
				# Keep submitting; harmless once eliminated (the all-AI table auto-resolves).
				_ws.send_text(JSON.stringify({"type": "end_turn"}))
		"game_over":
			_game_over = true
			print("[obs] game over at round %d (winner p%s)" % [_round, msg.get("winner_id", "?")])
			_summary()

func _scan(state: Dictionary) -> void:
	for p in state.get("players", []):
		var pid := int(p.get("id", -1))
		if pid >= 0 and not _persona.has(pid):
			_persona[pid] = str(p.get("player_name", "p%d" % pid))
	for al in state.get("alliances", []):
		var key := "p%s+p%s" % [al.get("player_a", "?"), al.get("player_b", "?")]
		var st := str(al.get("status", "?"))
		if _alliances_seen.get(key, "") != st:
			_alliances_seen[key] = st
			print("[obs]   [alliance] %s → %s" % [key, st])

func _note_chat(sender: int, recip: int, sender_name: String, text: String) -> void:
	if text.strip_edges().is_empty():
		return
	var key := "%d>%d:%s" % [sender, recip, text]
	if _seen_chat.has(key):
		return
	_seen_chat[key] = true
	_chat_count += 1
	var to := "all" if recip < 0 else ("me" if recip == _my_id else "p%d" % recip)
	print("[obs]   [chat] %s → %s: %s" % [sender_name, to, text])

func _summary() -> void:
	if _done:
		return
	_done = true
	print("[obs] ================ SUMMARY (server-side truth) ================")
	print("[obs] rounds observed: %d, eliminated: %s, game over: %s" % [_round, _eliminated, _game_over])

	# The server save holds the UNpersonalised record — AI↔AI pacts and every chat line, which the client
	# never sees. This is the honest picture; the client-side counts below are a strict subset.
	var save := _read_server_save()
	var alliances: Array = save.get("alliances", [])
	var formed := 0
	for a in alliances:
		if str(a.get("status", "")) != "dissolved":
			formed += 1
		print("[obs]   alliance p%s+p%s: status=%s formed=t%s terminated_by=%s" % [
			a.get("player_a", "?"), a.get("player_b", "?"), a.get("status", "?"),
			a.get("formed_turn", "?"), a.get("terminated_by", -1)])
	var negs: Dictionary = save.get("alliance_negotiations", {})
	var chat: Array = save.get("chat_history", [])
	print("[obs] SERVER: alliances=%d (active/pending %d), open negotiations=%d, chat messages=%d" % [
		alliances.size(), formed, negs.size(), chat.size()])
	for m in chat:
		print("[obs]   [chat] p%s→%s: %s" % [m.get("sender_id", "?"),
			("all" if int(m.get("recipient_id", -1)) < 0 else "p%d" % int(m.get("recipient_id", -1))),
			str(m.get("text", ""))])

	# Decision-level view from llm_eval.jsonl (the tail covering this run): the real inference health.
	var ev := _eval_tail(70)
	print("[obs] LLM decisions (last %d records): %s" % [ev.get("n", 0), ev.get("line", "?")])
	print("[obs] client SAW (subset — no AI↔AI): chat %d, alliances %d" % [_chat_count, _alliances_seen.size()])

	var live := chat.size() > 0 or alliances.size() > 0 or int(ev.get("diplo", 0)) > 0
	print("[obs] OBSERVATION: %s" % (
		("MP+LLM is live — %d fallbacks over %d LLM turns, %d diplomacy actions, %d chat message(s). "
			% [int(ev.get("fb", 0)), int(ev.get("n", 0)), int(ev.get("diplo", 0)), chat.size()])
		+ ("Note: %d proposals but %d alliance(s) FORMED — negotiations did not converge." % [int(ev.get("diplo", 0)), formed] if formed == 0 and int(ev.get("diplo", 0)) > 0 else "")
		if live else "no diplomacy or chat on the server either — check inference / diplomacy wiring."))
	quit(0)


func _read_server_save() -> Dictionary:
	var path := "user://mp_saves/%s.json" % _code
	if _code.is_empty() or not FileAccess.file_exists(path):
		return {}
	var env = JSON.parse_string(FileAccess.open(path, FileAccess.READ).get_as_text())
	return env if typeof(env) == TYPE_DICTIONARY else {}


## Summarise the last `n` records of the shared llm_eval.jsonl — this run's tail. Fallbacks (inference
## health), chat decisions and diplomacy-action count. Not exact-scoped to this game, but the tail is it.
func _eval_tail(n: int) -> Dictionary:
	var path := "user://llm_eval.jsonl"
	if not FileAccess.file_exists(path):
		return {"n": 0, "line": "(no eval log)"}
	var lines: Array[String] = []
	var f := FileAccess.open(path, FileAccess.READ)
	while not f.eof_reached():
		var l := f.get_line()
		if not l.strip_edges().is_empty():
			lines.append(l)
	f.close()
	var start: int = maxi(0, lines.size() - n)
	var fb := 0
	var speak := 0
	var diplo := 0
	var cnt := 0
	for i in range(start, lines.size()):
		var r = JSON.parse_string(lines[i])
		if typeof(r) != TYPE_DICTIONARY:
			continue
		cnt += 1
		if bool(r.get("fallback", false)):
			fb += 1
		if r.has("chat"):
			speak += 1
		diplo += (r.get("diplomacy", []) as Array).size()
	return {"n": cnt, "fb": fb, "speak": speak, "diplo": diplo,
		"line": "fallbacks=%d, chat=%d, diplomacy actions=%d" % [fb, speak, diplo]}
