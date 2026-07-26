extends SceneTree

## MP-77a regression — a session RESTORED AT SERVER STARTUP must not run its round-start AI gathering
## until a human is actually at the table. Run with:
##     godot --headless --script res://tools/deferred_gather_test.gd
##
## Why this matters: for an LLM slot, gathering means an HTTP call to the model server per player. A
## server restart restores every saved game at once (server_main._restore_sessions), so the old
## behaviour fired one LLM turn per restored game against an idle server — for games nobody was
## playing, and possibly before the model server was even up.
##
## The whole chain here is the REAL producer: a real GameSession plays a real turn-1 start, writes its
## save with the real _save_mp_game, and a SECOND session restores it with the real resume_from_save —
## exactly what the startup restore does. Only the transport is inert: server_main is instantiated but
## never listens, and its send_to_peer drops messages for peer ids it doesn't know, so no fixture
## stands in for any session logic.
##
## Fails BEFORE the fix at check 2: resume_from_save started the gathering immediately.

const CODE := "ZZTS"
const SAVE_PATH := "user://mp_saves/%s.json" % CODE
const AI_PID := 1  # slot 1 is the AI in the 2-player setup below


func _init() -> void:
	# Real transport object, never listening — see the note above.
	var server: Node = load("res://scripts/server_main.gd").new()

	# ── Arrange: play a real game to its first round-start, then save it ──────────────────────────
	var live := GameSession.new()
	live.init(CODE, server)
	root.add_child(live)
	live.add_player(1, "Human", false, {
		"max_players": 2, "galaxy_size": "small", "seed": 777777,
		"slots": [{"type": "human"}, {"type": "ai", "tactic": Player.AiTactic.BALANCED}],
	})
	live._handle_start_game(0, {})
	if live._game == null:
		_report(false, "setup failed: the live session never instantiated its game")
		return
	# Sanity: with a human connected the gathering DOES run — otherwise a broken gate would make
	# every check below pass for the wrong reason.
	var started_with_human: bool = live._prefetch_active and not live._gathering_deferred
	await _wait_until(func(): return live._prefetch_done, 600)
	print("[defer] with a human connected: gathering started=%s, done=%s, decisions=%d" % [
		started_with_human, live._prefetch_done, live._prefetch_gathered.size()])
	live._save_mp_game()
	if not FileAccess.file_exists(SAVE_PATH):
		_report(false, "setup failed: _save_mp_game wrote no %s" % SAVE_PATH)
		return
	live.queue_free()

	# ── Act 1: restore it the way the server does at startup — nobody connected ───────────────────
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	var restored := GameSession.new()
	restored.init(CODE, server)
	root.add_child(restored)
	if not restored.resume_from_save(envelope):
		_report(false, "setup failed: resume_from_save rejected the save just written")
		return
	var deferred_at_restore: bool = restored._gathering_deferred and not restored._prefetch_active
	# Give a would-be background gather several frames to betray itself.
	for _i in range(30):
		await process_frame
	var idle_after_restore: bool = restored._prefetch_gathered.is_empty() and not restored._prefetch_active
	print("[defer] restored unattended: deferred=%s, still idle after 30 frames=%s (gathered %d)" % [
		deferred_at_restore, idle_after_restore, restored._prefetch_gathered.size()])

	# ── Act 2: the human reconnects — now the same work must run ──────────────────────────────────
	var token: String = str(restored._players[0]["token"])
	var res: Dictionary = restored.reconnect_player(2, token)
	var reconnected: bool = res.has("player_id")
	var started_on_reconnect: bool = restored._prefetch_active and not restored._gathering_deferred
	await _wait_until(func(): return restored._prefetch_done, 600)
	var gathered_ai: bool = restored._prefetch_gathered.has(AI_PID)
	print("[defer] after reconnect: accepted=%s, gathering started=%s, done=%s, AI decided=%s" % [
		reconnected, started_on_reconnect, restored._prefetch_done, gathered_ai])

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var ok := started_with_human and deferred_at_restore and idle_after_restore \
			and reconnected and started_on_reconnect and gathered_ai
	_report(ok, "unattended restore defers the gathering (%s), the reconnect runs it (%s)" % [
		deferred_at_restore and idle_after_restore, started_on_reconnect and gathered_ai])


## Await `cond` becoming true, at most `max_frames` frames (a hung gather must not hang the test).
func _wait_until(cond: Callable, max_frames: int) -> void:
	var frames := 0
	while not cond.call() and frames < max_frames:
		await process_frame
		frames += 1


func _report(ok: bool, detail: String) -> void:
	print("[defer] RESULT %s — %s" % ["PASS" if ok else "FAIL", detail])
	quit(0 if ok else 1)
