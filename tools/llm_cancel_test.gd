extends SceneTree

## Cancelling an in-flight LLM request is not a failure (LM-46).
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

	var ok := _fails.is_empty()
	print("[llmc] RESULT %s — cancelling is silent, a real failure still speaks%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## Parks on the chat call so the test can cancel it mid-flight and still see what it returned.
func _start_chat(ctl, url: String, holder: Dictionary) -> void:
	holder["out"] = await ctl._chat([{"role": "user", "content": "hi"}], "", 0.7, url, "test-model")
	holder["done"] = true


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[llmc]   FAIL ", msg)
