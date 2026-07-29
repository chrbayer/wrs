extends SceneTree

## LLM availability and cancellation (LM-86, LM-87).
##
## Part two (LM-87) checks that the setup screen only OFFERS LLM opponents where one can actually be
## fielded: a reachable endpoint. Without that gate the screen listed them everywhere and picking
## "LLM: Warlord" silently produced a heuristic opponent (LM-35) — playable, but a lie.
##
## Part one (LM-86): cancelling an in-flight request is not a failure.
##
## `cancel_inflight()` cannot rely on `HTTPRequest.cancel_request()` emitting anything, so it emits a
## synthetic `RESULT_NO_RESPONSE` itself to unpark the coroutine waiting on `request_completed`.
## That resumed coroutine then saw status 0 and reported a chat failure — so leaving a running game
## to the main menu printed a warning and a CHAT FAIL line for something the player just asked for.
## An error message for a normal exit is worse than none: it teaches the reader to skip the ones that
## matter.
##
## The positive control is the point of this test: a REAL failure must still be reported. Silencing
## the cancel is only correct if it silences nothing else.
##
## Both cases run against a local socket, so no LLM server is needed:
##   * cancelled  — a TCPServer that accepts and never answers, so the request is genuinely in flight
##   * refused    — a port nobody listens on
##
## Run:  godot --headless --script res://tools/llm_cancel_test.gd

const LlmScript = preload("res://scripts/llm_ai_controller.gd")

var _fails: Array[String] = []


func _init() -> void:
	# ── 1. Cancelled mid-flight: quiet.
	var server := TCPServer.new()
	var port := 47653
	while server.listen(port, "127.0.0.1") != OK and port < 47700:
		port += 1
	if not server.is_listening():
		_fail("could not open a local port — the cancel case cannot be exercised")
	else:
		var ctl = LlmScript.new()
		root.add_child(ctl)
		await process_frame
		# A coroutine's return value cannot be held without awaiting it, so a wrapper parks on it and
		# drops the answer into `holder` — that is what lets the test cancel while it is in flight.
		var holder := {"done": false, "out": null}
		_start_chat(ctl, "http://127.0.0.1:%d/v1/chat/completions" % port, holder)
		# Let the request reach the socket and park on request_completed.
		var conn: StreamPeerTCP = null
		for i in range(120):
			await process_frame
			if conn == null and server.is_connection_available():
				conn = server.take_connection()   # accept, then answer nothing at all
			if conn != null and i > 20:
				break
		if conn == null:
			_fail("the request never reached the local server — nothing was in flight to cancel")
		ctl._busy = true            # what execute_turn_async holds while a turn is running
		ctl.cancel_inflight()
		for i in range(120):
			await process_frame
			if holder["done"]:
				break
		if not holder["done"]:
			_fail("the cancelled request never unparked — cancel_inflight left a coroutine hanging")
		elif str(holder["out"]) != "":
			_fail("a cancelled request returned content instead of nothing: %s" % str(holder["out"]))
		if ctl.last_chat_error != "":
			_fail("cancelling was recorded as a chat failure: %s" % ctl.last_chat_error)
		ctl.free()
		server.stop()

	# ── 2. The exception is bound to the DELIBERATE abort, not to the symptom. The very same
	#      RESULT_NO_RESPONSE, arriving without a cancellation, is a real failure and must be
	#      reported — otherwise a dropped connection would look like a normal exit for ever after.
	var server2 := TCPServer.new()
	var port2 := 47701
	while server2.listen(port2, "127.0.0.1") != OK and port2 < 47750:
		port2 += 1
	if not server2.is_listening():
		_fail("could not open a second local port — the symptom case cannot be exercised")
	else:
		var ctl2 = LlmScript.new()
		root.add_child(ctl2)
		await process_frame
		var holder2 := {"done": false, "out": null}
		_start_chat(ctl2, "http://127.0.0.1:%d/v1/chat/completions" % port2, holder2)
		var conn2: StreamPeerTCP = null
		for i in range(120):
			await process_frame
			if conn2 == null and server2.is_connection_available():
				conn2 = server2.take_connection()
			if conn2 != null and i > 20:
				break
		if conn2 == null:
			_fail("the second request never reached the local server")
		# NO cancel_inflight() here — just the same result code the cancellation produces.
		ctl2._http.request_completed.emit(HTTPRequest.RESULT_NO_RESPONSE, 0,
			PackedStringArray(), PackedByteArray())
		for i in range(120):
			await process_frame
			if holder2["done"]:
				break
		if not holder2["done"]:
			_fail("the uncancelled request never unparked")
		elif ctl2.last_chat_error == "":
			_fail("a RESULT_NO_RESPONSE without a cancellation was silenced — the guard keys on the "
				+ "symptom instead of on the deliberate abort")
		else:
			print("[llmc]   uncancelled result 6 still reported: %s" % ctl2.last_chat_error.substr(0, 60))
		if ctl2._aborted:
			_fail("a plain failure set the abort flag — the next request would be silenced too")
		ctl2.free()
		server2.stop()

	# ── 3. Positive control: a connection that is genuinely refused MUST still be reported, or this
	#      fix would have turned every real outage into silence.
	var dead := LlmScript.new()
	root.add_child(dead)
	await process_frame
	var refused = await dead._chat([{"role": "user", "content": "hi"}], "",
		0.7, "http://127.0.0.1:47799/v1/chat/completions", "test-model")
	if str(refused) != "":
		_fail("a refused request returned content: %s" % str(refused))
	if dead.last_chat_error == "":
		_fail("a REAL connection failure was silenced — the cancel guard is too wide")
	elif dead._aborted:
		_fail("a refused connection set the abort flag, which would silence everything after it")
	else:
		print("[llmc]   real failure still reported: %s" % dead.last_chat_error.substr(0, 70))
	dead.free()

	# ── 4. LM-87: the probe itself, against real sockets — a server that answers, and a port where
	#      nothing listens. "Reachable" means an HTTP response ARRIVED; the status does not matter.
	var probe_srv := TCPServer.new()
	var pport := 47810
	while probe_srv.listen(pport, "127.0.0.1") != OK and pport < 47850:
		pport += 1
	var host := Node.new()
	root.add_child(host)
	await process_frame
	var saved_endpoint: String = LlmConfig.ENDPOINT
	LlmConfig.ENDPOINT = "http://127.0.0.1:%d/v1/chat/completions" % pport
	var live := {"v": null}
	_probe(host, live)
	var conn: StreamPeerTCP = null
	var answered := false
	for i in range(300):
		await process_frame
		if conn == null and probe_srv.is_connection_available():
			conn = probe_srv.take_connection()
		if conn != null:
			conn.poll()
			if not answered and conn.get_available_bytes() > 0:
				conn.put_data(("HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\n{}").to_utf8_buffer())
				conn.poll()
				answered = true
		if live["v"] != null:
			break
	if live["v"] != true:
		_fail("a reachable endpoint was reported as unavailable (%s)" % str(live["v"]))
	probe_srv.stop()
	LlmConfig.ENDPOINT = "http://127.0.0.1:47899/v1/chat/completions"
	var dead_probe := {"v": null}
	_probe(host, dead_probe)
	for i in range(300):
		await process_frame
		if dead_probe["v"] != null:
			break
	if dead_probe["v"] != false:
		_fail("a port with nothing behind it was reported as available (%s)" % str(dead_probe["v"]))

	# ── 5. And the consequence: with no endpoint the setup screen offers no LLM slot, with one it
	#      does. This is the part that matters to a player — the probe is only the means.
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._llm_available = 0
	game._rebuild_player_config(2)
	await process_frame
	if _has_llm_entry(game):
		_fail("LLM opponents are offered although no endpoint answers")
	game._llm_available = 1
	game._rebuild_player_config(2)
	await process_frame
	if not _has_llm_entry(game):
		_fail("LLM opponents are NOT offered although the endpoint answers — the gate is stuck shut")
	else:
		print("[llmc]   setup screen follows the probe: hidden without an endpoint, offered with one")
	game.free()
	host.free()
	LlmConfig.ENDPOINT = saved_endpoint

	var ok := _fails.is_empty()
	print("[llmc] RESULT %s — cancel is silent, real failures speak, LLM offered only when reachable%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## Runs the probe and drops the answer where the caller can see it.
func _probe(host: Node, out: Dictionary) -> void:
	out["v"] = await LlmConfig.probe_primary(host)


## Does any player row offer an LLM tactic?
func _has_llm_entry(game) -> bool:
	for row in game.player_config_container.get_children():
		for child in row.get_children():
			if child is OptionButton:
				var opt := child as OptionButton
				for i in range(opt.item_count):
					if opt.get_item_id(i) == Player.AiTactic.LLM:
						return true
	return false


## Parks on the chat call so the test can cancel it mid-flight and still see what it returned.
func _start_chat(ctl, url: String, holder: Dictionary) -> void:
	holder["out"] = await ctl._chat([{"role": "user", "content": "hi"}], "", 0.7, url, "test-model")
	holder["done"] = true


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[llmc]   FAIL ", msg)
