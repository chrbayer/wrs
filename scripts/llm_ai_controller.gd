class_name LlmAiController
extends Node

## FUT-37 — LLM-backed AI player (Phase 2 hybrid; diplomacy deferred).
##
## Node (owns an HTTPRequest) that mirrors AiController.execute_turn's contract but resolves the turn
## by asking a local llama.cpp model (:8001). The model SELECTS among engine-generated legal options
## (LlmPromptBuilder); the engine builds the actual orders (amounts/garrisons) — "LLM decides, engine
## executes". Any failure (timeout / bad JSON / illegal ids) falls back to the heuristic AiController
## for that turn, so a turn is never lost or illegal.
##
## Turn flow is two-stage (FUT-37 §10.1), run as ONE growing conversation so the system prefix and
## per-turn world digest stay KV-cached across both calls:
##   Stage 1 (doctrine): [system] [user: world+options+stage1]            → free reasoning → doctrine JSON
##   Stage 2 (orders):   …+[assistant: doctrine] [user: stage2]           → GBNF-constrained orders JSON
## The chosen doctrine is persisted in ai_state and fed back next turn for continuity.

var persona_key: String = LlmConfig.DEFAULT_PERSONA
# Fixed server KV slot(s) for this player (id_slot), set by main. Keeps this player's prompt cache warm in
# its own slot across turns. With SLOTS_PER_PLAYER=1 both are the same slot; with 2 they differ (Stage-1
# and Stage-2 on separate slots). -1 = let the server pick (single-slot / no pinning).
var slot_stage1: int = -1
var slot_stage2: int = -1
# FUT-44 / TODO-93: the game's actual victory condition ("conquest"|"dom75"|"dom60") and whether a shared
# (allied) win is enabled. Set by main._get_llm_controller at creation so the prompt tells the model the
# real objective (was hardcoded to dom60) and whether allying to a joint win is even possible.
var victory_condition: String = "conquest"
var allied_victory: bool = false
# FUT-45 P2: the game's module ruleset, set by main._get_llm_controller. The prompt describes/offers ONLY
# active modules (disabled ones are removed from rules_digest/options/schema, so the model never reasons
# about mechanics it cannot use). null → treated as FULL (everything on = pre-P2 behaviour).
var ruleset: Ruleset = null
var _http: HTTPRequest
var _busy: bool = false  # guards the single HTTPRequest against overlapping calls on this controller
## ToDo #173 — THE GAME'S SEED, so a request can be sampled REPRODUCIBLY.
##
## ⚠ Without this every LLM measurement in this project has been unpaired. Two runs of the same code on
## the same seed differ in decision count and turn count (#172 measured 1014 against 1012 decisions, 19
## against 26 turns), so a before/after comparison of an LLM change could never be a paired one — #172's
## own before/after half had to be voided, and #174/#175 could only be read as "either the difference is
## stark or it says nothing".
##
## Set by `main._get_llm_controller()` — on the reuse path too, exactly like `victory_condition`. A field
## the factory sets only when it CREATES the controller is the AL-79/#155 shape: the one call site that
## keeps the stale value is usually the measurement one.
var game_seed: int = 0
var _seed_turn: int = 0
var _seed_player: int = 0

var _stage_label: String = ""   # tag for the current _chat call (stage1/stage2), used in telemetry
var _turn_calls: Array = []     # per-call telemetry for the current turn (ts/bytes/status/ms)
# Set true when the controller is cancelled (quit / new game / abort). An async turn can outlive the game
# it was computed for: if a request completes just as the game tears down, the coroutine resumes and would
# touch freed StarSystem nodes / shrunk arrays (state was snapshot with live node refs). After each await
# the resolver checks this and bails with {} instead of applying a turn against a dead game.
var _aborted: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = LlmConfig.REQUEST_TIMEOUT_SEC
	_http.body_size_limit = -1  # no cap on the response body (long reasoning + JSON)
	# Poll the socket on the MAIN loop, not a worker thread. use_threads=true was originally needed to avoid
	# main-thread starvation when all LLM players fired Stage-1 at once (concurrent sockets → server 5s read
	# timeout → result 4). But the §17 single-slot serialization made inference strictly one-at-a-time, so
	# only ONE request is ever in flight and the main thread is idle (awaiting) while it runs — there is
	# nothing to starve. use_threads=true then merely made the request thread BUSY-POLL the socket at ~100%
	# CPU during the (slow) LLM generation (thermal). use_threads=false polls in _process on the now
	# FPS-capped main loop → no busy-spin, response still detected within a frame; it also removes the worker
	# thread whose join-on-free caused the exit hang (the cancel-on-quit path becomes a harmless no-op).
	_http.use_threads = false
	add_child(_http)


## Abort any in-flight request. use_threads spawns a worker that blocks on the socket read to the (slow)
## llama server; if the node is freed mid-request its destructor JOINS that thread and the app hangs on
## exit (up to REQUEST_TIMEOUT_SEC) with leaked resources. cancel_request() stops the worker promptly and
## is a no-op if idle. Call it before freeing, and _exit_tree covers teardown (quit / queue_free) too —
## EXIT_TREE runs before the blocking destructor, so the thread is already stopped when _http is deleted.
func cancel_inflight() -> void:
	_aborted = true
	if is_instance_valid(_http):
		_http.cancel_request()
		# Wake any coroutine parked on `await _http.request_completed` so it unwinds and frees itself
		# instead of lingering as a leaked ObjectDB instance at exit — cancel_request() never emits the
		# signal. Harmless when idle (no awaiter); the _aborted guard makes the resumed coroutine bail
		# with {} before it touches the (now torn-down) game state.
		if _busy:
			_http.request_completed.emit(HTTPRequest.RESULT_NO_RESPONSE, 0, PackedStringArray(), PackedByteArray())


func _exit_tree() -> void:
	cancel_inflight()


## Async turn resolution — same inputs/output as AiController.execute_turn. Re-entrancy guard: this
## controller owns ONE HTTPRequest, so a second concurrent call (e.g. a stray duplicate prefetch while
## a slow request is still in flight) would crash with "HTTPRequest is processing a request". In that
## case we resolve the turn with the heuristic instead of stacking a request on the busy node.
func execute_turn_async(player_id: int, tactic: int, p_systems: Array, fleets: Array,
		p_system_memory: Dictionary, p_shield_lines: Array = [], p_shield_activations: Array = [],
		p_stations: Array = [], p_ai_state: Dictionary = {}, p_combat_reports: Array = [],
		p_current_turn: int = 0, p_alliances: Array = [], p_negotiations: Array = [],
		p_players_info: Array = [], p_contested_ids: Array = [],
		p_next_contested_rotation_turn: int = 0, p_chat: Array = [], p_relations: Array = []) -> Dictionary:
	if _aborted:
		return {}  # controller cancelled (quit / new game) — don't start a turn against a dead game
	if _busy:
		push_warning("LlmAiController: request already in flight for this player — heuristic fallback this turn.")
		return _fallback(player_id, tactic, p_systems, fleets, p_system_memory, p_shield_lines,
			p_shield_activations, p_stations, p_ai_state, p_combat_reports, p_current_turn,
			p_alliances, p_negotiations, p_players_info, p_contested_ids, p_next_contested_rotation_turn)
	_busy = true
	var result: Dictionary = await _resolve_turn(player_id, tactic, p_systems, fleets,
		p_system_memory, p_shield_lines, p_shield_activations, p_stations, p_ai_state, p_combat_reports,
		p_current_turn, p_alliances, p_negotiations, p_players_info, p_contested_ids,
		p_next_contested_rotation_turn, p_chat, p_relations)
	_busy = false
	return result


## Turn body — assumes the busy guard above holds. Always returns a valid order dict (heuristic
## fallback on any failure), so a turn is never lost.
func _resolve_turn(player_id: int, tactic: int, p_systems: Array, fleets: Array,
		p_system_memory: Dictionary, p_shield_lines: Array = [], p_shield_activations: Array = [],
		p_stations: Array = [], p_ai_state: Dictionary = {}, p_combat_reports: Array = [],
		p_current_turn: int = 0, p_alliances: Array = [], p_negotiations: Array = [],
		p_players_info: Array = [], p_contested_ids: Array = [],
		p_next_contested_rotation_turn: int = 0, p_chat: Array = [], p_relations: Array = []) -> Dictionary:

	var state: Dictionary = AiController._build_state(player_id, tactic, p_systems, fleets,
		p_system_memory, p_shield_lines, p_shield_activations, p_stations, p_ai_state,
		p_combat_reports, p_current_turn, p_alliances, p_negotiations, p_players_info)

	state["contested_ids"] = p_contested_ids
	state["relations"] = p_relations  # FUT-47: flat relations-ledger array (see _relations_to_array)
	state["next_contested_rotation_turn"] = p_next_contested_rotation_turn
	state["victory_condition"] = victory_condition  # TODO-93
	state["ruleset"] = ruleset if ruleset != null else Ruleset.new()  # FUT-45 P2: null → FULL
	state["allied_victory"] = allied_victory
	state["prev_doctrine"] = p_ai_state.get("llm_doctrine", {})
	state["prev_dominance"] = float(p_ai_state.get("llm_prev_dominance", -1.0))
	# ToDo #120: last turn's front count and free room, so the entry-side pressure can report what
	# CHANGED instead of what merely holds. Same carry shape as prev_dominance (#106) — and the same
	# trap: written here, it must also be SEEDED in AiController.new_ai_state or it is always -1.
	state["prev_fronts"] = int(p_ai_state.get("llm_prev_fronts", -1))
	state["prev_free_near"] = int(p_ai_state.get("llm_prev_free_near", -1))
	state["prev_alive"] = int(p_ai_state.get("llm_prev_alive", -1))  # ToDo #163
	state["prev_ally"] = p_ai_state.get("llm_prev_ally", {})  # ToDo #123, per partner
	state["prev_notes"] = p_ai_state.get("llm_notes", {})  # FUT-47 B: own subjective reads of others
	state["chat"] = p_chat  # FUT-47 B: needed to decide who we have real social history with

	# One structured record per turn (latency / doctrine / order stats / fallback) for analysis.
	_turn_calls = []
	# ToDo #173: what this turn's sampling seeds are derived from (see `_sampling_seed`).
	_seed_turn = p_current_turn
	_seed_player = player_id
	var rec := {"turn": p_current_turn, "player": player_id, "persona": persona_key,
		"grammar": false, "fallback": false}
	var fb := func(reason: String) -> Dictionary:
		if _aborted:
			return {}  # game torn down mid-turn — the heuristic would run on freed/stale arrays
		push_warning("LlmAiController: %s — heuristic fallback this turn." % reason)
		rec["fallback"] = true
		rec["fallback_reason"] = reason
		rec["calls"] = _turn_calls
		_log_eval(rec)
		return _fallback(player_id, tactic, p_systems, fleets, p_system_memory, p_shield_lines,
			p_shield_activations, p_stations, p_ai_state, p_combat_reports, p_current_turn,
			p_alliances, p_negotiations, p_players_info, p_contested_ids, p_next_contested_rotation_turn)

	# FUT-45 P2: the ruleset gates diplomacy/chat (and station/shield options inside tool_options).
	var rs: Ruleset = state["ruleset"]
	# ToDo #17 A/B: arm B fuses the two stages into one constrained call. The per-turn body below is
	# identical in both arms — only the trailing instruction, the grammar and the number of calls differ.
	var single: bool = LlmConfig.SINGLE_CALL
	rec["single_call"] = single
	# ── Stage 1: direction. World + options are the cacheable per-turn prefix shared with Stage 2.
	var stage1_user: String = (LlmPromptBuilder.world_state(state) + "\n\n"
		+ LlmPromptBuilder.action_options(state) + LlmPromptBuilder.tool_options(state)
		+ LlmPromptBuilder.diplomacy_options(state)
		+ (LlmPromptBuilder.chat_digest(p_chat, player_id) if rs.diplomacy else "")
		+ LlmPromptBuilder.situation_block(state)              # FUT-49 §6: where you sit in the universe
		+ LlmPromptBuilder.relations_digest(state, player_id)  # FUT-47: persistent grudge/trust facts
		+ (LlmPromptBuilder.single_call_instruction() if single else LlmPromptBuilder.stage1_instruction()))
	var messages := [
		{"role": "system", "content": LlmPromptBuilder.system_prompt(persona_key, state["ruleset"], single)},
		{"role": "user", "content": stage1_user},
	]
	# Track total prompt size — it grows with the empire and is the prime suspect for late-game
	# connection drops; recording it lets us correlate failures with prompt length in the eval log.
	rec["prompt_chars"] = str(messages[0]["content"]).length() + stage1_user.length()
	_log("turn %d player %d [%s] STAGE1" % [p_current_turn, player_id, persona_key], messages, "")
	_stage_label = "stage1"
	var t0 := Time.get_ticks_msec()
	# GBNF-constrained on the (reasoning-free) grammar instance — the doctrine JSON is guaranteed
	# well-formed, so no hollow/malformed doctrine and no <think> to strip.
	rec["grammar_stage1"] = true
	# Arm B answers both objects at once, at the ORDERS temperature — with one call there is only one
	# temperature to pick, and legality is the half that a wrong choice would visibly break. Losing the hot
	# 0.7 persona pass is exactly the cost this experiment is meant to price.
	var single_grammar := LlmPromptBuilder.single_call_grammar(rs, state) if single else LlmPromptBuilder.stage1_grammar(rs, state)
	var single_temp := LlmConfig.TEMPERATURE_ORDERS if single else LlmConfig.TEMPERATURE
	var single_orders := ""  # arm B: the "orders" half, carried to where Stage 2 would have produced it
	var doctrine_raw: String = await _chat(messages, single_grammar, single_temp,
		_grammar_ep(), LlmConfig.GRAMMAR_MODEL)
	if single:
		var split := _split_single_call(doctrine_raw)
		doctrine_raw = str(split.get("doctrine", ""))
		single_orders = str(split.get("orders", ""))
	var doctrine: Dictionary = _parse_doctrine(doctrine_raw)
	# One cheap retry on a transient empty response before the turn falls back to the heuristic AI.
	# Skip it when cancelled — a cancel wakes this coroutine with an empty response, and retrying would
	# re-arm an await (timer / new request) and leave the controller _busy while the game is being freed.
	if not _doctrine_ok(doctrine) and not _aborted:
		# UI-42: frame-based, so cancel_inflight()/quit can unpark it — a timer wait would leave this
		# coroutine suspended for ever when the app closes mid-retry.
		var _wait_left := 1.5
		while _wait_left > 0.0 and not _aborted:
			await get_tree().process_frame
			_wait_left -= 0.016
		doctrine_raw = await _chat(messages, single_grammar, single_temp,
			_grammar_ep(), LlmConfig.GRAMMAR_MODEL)
		if single:
			var retry_split := _split_single_call(doctrine_raw)
			doctrine_raw = str(retry_split.get("doctrine", ""))
			single_orders = str(retry_split.get("orders", ""))
		doctrine = _parse_doctrine(doctrine_raw)
	rec["stage1_ms"] = Time.get_ticks_msec() - t0
	rec["stage1_len"] = doctrine_raw.length()
	_log("turn %d player %d STAGE1 RESPONSE" % [p_current_turn, player_id], [],
		doctrine_raw if not doctrine_raw.is_empty() else "(empty / request failed)")
	if doctrine_raw.is_empty():
		return fb.call("no Stage 1 response" + (" — " + last_chat_error if not last_chat_error.is_empty() else " (empty content)"))
	rec["doctrine"] = doctrine
	# ToDo #119 — was the board ARGUING for a pact when the answer came? Without this the 95 % of turns
	# answering "no" are indistinguishable: a considered refusal under pressure and a trivial one with
	# nothing to weigh look identical. One boolean beats forcing a justification out of every non-action.
	# ToDo #120: WHICH reasons fired, not just whether any did. The boolean could not distinguish an
	# inert reason from a rare one, which is how the always-on version survived four runs.
	var ap_parts: Array = LlmPromptBuilder.alliance_pressure_parts(state)
	rec["ally_pressure"] = not ap_parts.is_empty()
	rec["ally_pressure_parts"] = ap_parts.size()
	# ToDo #120: the ANSWER as its own field, not only inside `doctrine`. Reading it off the diplomacy
	# actions instead cannot separate "yes, but proposed nothing" from "no" — and the yes-rate against the
	# pressure is the whole measurement, so it must not depend on reconstructing it.
	rec["seek_ally"] = bool(doctrine.get("seek_ally", false))
	# ToDo #120 follow-up: the EXIT side measured the same way, or the asymmetry between the two stays an
	# assumption. How many pacts stood, and how many reasons to leave they carried — with this the next run
	# can crosstab terminate-rate against pressure exactly as seek_ally is crosstabbed against it now.
	var pacts := 0
	var bp_parts := 0
	for al in state.get("alliances", []):
		if str(al.get("status", "")) != "active":
			continue
		var pa: int = int(al.get("player_a", -1))
		var pb: int = int(al.get("player_b", -1))
		if pa != player_id and pb != player_id:
			continue
		pacts += 1
		bp_parts += LlmPromptBuilder.alliance_break_pressure_parts(state, pb if pa == player_id else pa).size()
	rec["pacts_open"] = pacts
	rec["break_pressure_parts"] = bp_parts
	rec["doctrine_parsed"] = not doctrine.is_empty()
	# FUT-47 B: fold THIS turn's reads in before anything downstream reads them — a judgement the model just
	# formed (a downgrade to "hostile" after a broken promise) has to colour the very message that answers it,
	# not only next turn's prompt. Same dict then carries into ai_state at the end of the turn.
	state["prev_notes"] = _merge_notes(p_ai_state.get("llm_notes", {}), doctrine, state, player_id, p_current_turn)
	# FUT-37 Phase 1 / FUT-45 P2: structured diplomacy — only when the diplomacy module is on.
	var diplomacy_actions: Array = _parse_diplomacy(doctrine_raw, state) if rs.diplomacy else []
	rec["diplomacy"] = diplomacy_actions
	# FUT-37 Phase 2: optional natural-language chat message from Stage 1 (part of the diplomacy module).
	var chat_msg: Dictionary = _parse_chat_message(doctrine_raw) if rs.diplomacy else {}
	# FUT-37: engine-side chat throttle — a hard floor on how often one player may speak, because a prompt
	# ("Silence is the DEFAULT … a few times per game") cannot hold a rate. Checked BEFORE the authoring
	# call, so a throttled turn also saves that request. Exempt: someone addressed us directly since we last
	# spoke — staying mute when asked a question reads as broken, and those exchanges are the point.
	# NOTE on the motivation: the ~74% chat rate this was written for does NOT reproduce on the current
	# build — measured 2026-07-22 over two runs, the model wants to speak on 12-15% of turns, so this fires
	# rarely (3 times in 184 player-turns). It is kept as a cap on the pathological case, not as a fix for
	# a live problem; LLM_CHAT_MIN_TURN_GAP is the knob if a future build gets chatty again.
	if not chat_msg.is_empty():
		var _last_chat: int = int(p_ai_state.get("llm_last_chat_turn", -9999))
		var _gap: int = p_current_turn - _last_chat
		if _gap < ShipTypes.LLM_CHAT_MIN_TURN_GAP and not _addressed_since(p_chat, player_id, _last_chat):
			rec["chat_throttled"] = {"last_chat_turn": _last_chat, "gap": _gap}
			chat_msg = {}
	# Chat-text offload (FUT-37): qwen decided WHETHER, TO WHOM and the message INTENT; when a larger prose
	# model is configured, have IT author the actual line from that intent + context. Kept out of the KV-cached
	# order conversation (separate endpoint) and non-fatal — on failure the turn keeps qwen's own text.
	if not chat_msg.is_empty() and LlmConfig.CHAT_AUTHORING and not _aborted:
		var t_chat := Time.get_ticks_msec()
		var authored: String = await _author_chat_text(player_id, int(chat_msg.get("recipient_id", -1)),
			str(chat_msg.get("text", "")), state, p_chat, doctrine)
		rec["chat_ms"] = Time.get_ticks_msec() - t_chat
		if not authored.is_empty():
			chat_msg["intent"] = str(chat_msg["text"])  # keep qwen's seed for the eval log
			chat_msg["text"] = authored
			chat_msg["authored"] = true
			chat_msg["authored_big"] = LlmConfig.chat_authoring_enabled()  # true=:8003 llama, false=:8001 qwen
	if not chat_msg.is_empty():
		rec["chat"] = chat_msg
	if _aborted:
		return {}  # game torn down during Stage-1 — stop before spending a Stage-2 request on a dead game

	# ── Stage 2: orders. Append the doctrine the model committed to (cleaned: just the doctrine JSON,
	# dropping any <think> reasoning — shorter context, and avoids re-templating a stale think block).
	var content := ""
	if single:
		# Arm B already has the orders from the single call — no second request. stage2_ms stays 0, which
		# is what the latency comparison reads.
		content = single_orders
		rec["grammar"] = true
		rec["stage2_ms"] = 0
		rec["stage2_len"] = content.length()
		_log("turn %d player %d SINGLE-CALL ORDERS PART" % [p_current_turn, player_id], [],
			content if not content.is_empty() else "(empty)")
	else:
		var doctrine_msg := _extract_json(doctrine_raw)
		if doctrine_msg.is_empty():
			doctrine_msg = doctrine_raw
		messages.append({"role": "assistant", "content": doctrine_msg})
		messages.append({"role": "user", "content": LlmPromptBuilder.stage2_instruction()})
		# Log only the appended turns — system + Stage-1 user prompt are already above in the log.
		_log("turn %d player %d STAGE2 REQUEST (appended)" % [p_current_turn, player_id],
			[messages[messages.size() - 2], messages[messages.size() - 1]], "")
		# Orders step: GBNF-constrained on the (reasoning-free) grammar instance — guaranteed well-formed JSON.
		_stage_label = "stage2"
		t0 = Time.get_ticks_msec()
		rec["grammar"] = true
		# ⚠ ToDo #183 — die ID-Alternativen MITSCHREIBEN. In qwen-moes Durchgang kam auf genau einem
		# Brett `"from": -1` durch, obwohl `srcid` dort nur "10" | "17" haetten sein duerfen, und der
		# Eintrag meldete `grammar: true`. Ohne die tatsaechlich gesendeten Regeln laesst sich nicht
		# entscheiden, ob die Konstruktion ein Loch hat oder der Server die Grammatik nicht angewandt
		# hat — beim naechsten Auftreten steht es hier.
		var _g2: String = LlmPromptBuilder.stage2_grammar(rs, state)
		for _gl in _g2.split("\n"):
			if _gl.begins_with("srcid") or _gl.begins_with("tgtid"):
				rec["g2_ids"] = str(rec.get("g2_ids", "")) + _gl + " | "
		if not rec.has("g2_ids"):
			rec["g2_ids"] = "KEINE srcid/tgtid — freies int, owned=%d known=%d" % [
				(state.get("owned_systems", []) as Array).size(),
				(state.get("known_systems", []) as Array).size()]
		content = await _chat(messages, _g2,
			LlmConfig.TEMPERATURE_ORDERS, _grammar_ep(), LlmConfig.GRAMMAR_MODEL)
		rec["stage2_ms"] = Time.get_ticks_msec() - t0
		rec["stage2_len"] = content.length()
	_log("turn %d player %d STAGE2 RESPONSE" % [p_current_turn, player_id], [],
		content if not content.is_empty() else "(empty / request failed)")
	if content.is_empty():
		return fb.call("no Stage 2 response — " + last_chat_error)
	if _aborted:
		return {}  # game torn down while Stage-2 was in flight — `state` holds now-freed StarSystem nodes

	var stats := {}
	var orders = _map_orders(content, state, stats)
	if orders == null:
		return fb.call("unparseable orders — " + last_chat_error)
	orders["diplomacy_actions"] = diplomacy_actions  # FUT-37 Phase 1: LLM diplomacy (replaces the [] stub)
	orders["chat_message"] = chat_msg  # FUT-37 Phase 2: {text, recipient_id} or {} — posted by the caller
	rec["orders"] = stats  # proposed / accepted / dropped per category (illegal-order signal)
	rec["calls"] = _turn_calls  # per-call telemetry (ts / req+resp bytes / status / ms)
	if not doctrine.is_empty():
		var doc_store: Dictionary = doctrine.duplicate()
		doc_store.erase("notes")  # FUT-47 B: notes live in llm_notes; don't duplicate them into the doctrine
		orders["ai_state"]["llm_doctrine"] = doc_store  # carry for next-turn continuity
	orders["ai_state"]["llm_prev_dominance"] = float(state.get("own_dominance", -1.0))  # for trend next turn
	var sit_now: Dictionary = LlmPromptBuilder.ally_situation(state)  # ToDo #120: for the trend next turn
	orders["ai_state"]["llm_prev_fronts"] = int(sit_now["fronts"])
	orders["ai_state"]["llm_prev_free_near"] = int(sit_now["free_near"])
	var alive_now := 0
	for _pi in state.get("players_info", []):
		var _el: bool = bool(_pi.is_eliminated) if (typeof(_pi) == TYPE_OBJECT) else bool(_pi.get("is_eliminated", false))
		if not _el:
			alive_now += 1
	orders["ai_state"]["llm_prev_alive"] = alive_now  # ToDo #163
	orders["ai_state"]["llm_prev_ally"] = LlmPromptBuilder.ally_pact_situation(state)  # ToDo #123
	# FUT-47 B: the notes were already merged before the chat stage (see _merge_notes) — carry them on.
	if not state["prev_notes"].is_empty():
		orders["ai_state"]["llm_notes"] = state["prev_notes"]
	# FUT-37: remember when we last spoke, for the chat throttle. Set here (not at the parse) because only
	# this path actually delivers the message — a Stage-2 failure falls back to the heuristic and posts none.
	if not chat_msg.is_empty():
		orders["ai_state"]["llm_last_chat_turn"] = p_current_turn
	_log_eval(rec)
	return orders


## FUT-47 B: merge this turn's subjective reads into the carried ones. A new note REPLACES the old one for
## that player (the model is told to keep it current, not to append history); untouched players keep theirs.
## The social-contact gate is enforced HERE too, not just asked for in the prompt: a read about someone we
## have never dealt with socially is map commentary, and the world state already supplies that fresh each
## turn. Capped at _NOTES_MAX, stalest dropped first, so a long game cannot grow the prompt without bound.
func _merge_notes(prev: Dictionary, doctrine: Dictionary, state: Dictionary, player_id: int,
		turn: int) -> Dictionary:
	var notes_state: Dictionary = prev.duplicate()
	# Same predicate the prompt gate offers (_notable_contacts): real social history AND something new since
	# the last read. Enforced here as well so a note the model writes anyway is dropped rather than kept.
	var eligible: Array = LlmPromptBuilder._notable_contacts(state, player_id, prev)
	for n in doctrine.get("notes", []):
		var np: int = int(n.get("p", -1))
		if np >= 0 and np != player_id and np in eligible:  # a note about yourself is meaningless
			notes_state[str(np)] = {
				"trust": str(n.get("trust", "")), "why": str(n.get("why", "")), "turn": turn}
	if notes_state.size() > LlmPromptBuilder._NOTES_MAX:
		var by_age: Array = notes_state.keys()
		by_age.sort_custom(func(x, y): return int(notes_state[x].get("turn", 0)) > int(notes_state[y].get("turn", 0)))
		for k in by_age.slice(LlmPromptBuilder._NOTES_MAX):
			notes_state.erase(k)
	return notes_state


## ToDo #173 — the sampler seed for the call about to go out, from four parts:
##
##   `game_seed`          two games of one run must not sample identically; the simulator gives game i
##                        `base + i` and the controllers are rebuilt between games, so this changes.
##   `_seed_turn`         the same player must not draw the same numbers every turn of a game.
##   `_seed_player`       nor two players in the same turn — their prompts differ, but a shared RNG
##                        stream would still couple them for no reason.
##   `_turn_calls.size()` the call INDEX inside the turn, and this one is load-bearing: stage 1, stage 2
##                        and the chat-authoring call must differ, and — the reason it is a count rather
##                        than the stage name — `_resolve_turn` RETRIES an empty doctrine once. With a
##                        seed that ignored the attempt, the retry would reproduce the empty answer it is
##                        there to escape. `_turn_calls` is appended AFTER the payload is built, so this
##                        reads as "how many calls this turn already went out".
##
## Two identical runs therefore take identical seeds as long as the call HISTORY is identical, which is
## exactly the condition under which they are comparable at all.
##
## ⚠ Masked to 31 bits: llama.cpp's `seed` is a 32-bit field and a negative value there means "random",
## which would silently restore the old behaviour on roughly half of all calls.
func _sampling_seed() -> int:
	var h: int = game_seed * 0x9E3779B1
	h = (h ^ (_seed_turn * 0x85EBCA6B)) * 0xC2B2AE35
	h = h ^ (_seed_player * 0x27D4EB2F)
	h = h ^ (_turn_calls.size() * 0x165667B1)
	return h & 0x7FFFFFFF


## Last _chat failure reason (HTTP status / server error body snippet) — surfaced into the eval log
## so an opaque "no Stage N response" fallback can actually be diagnosed.
var last_chat_error: String = ""

## POST the chat request; return the assistant message content, or "" on any failure.
## A non-empty `grammar` (GBNF) hard-constrains the output and replaces the json_object response_format.
## endpoint/model default to the primary (reasoning) instance; the structuring pass overrides them.
func _chat(messages: Array, grammar: String = "", temperature: float = LlmConfig.TEMPERATURE,
		endpoint: String = LlmConfig.ENDPOINT, model: String = LlmConfig.MODEL,
		force_json: bool = true, p_max_tokens: int = -1, send_think_hint: bool = true) -> String:
	last_chat_error = ""
	if _aborted:
		return ""  # controller cancelled — don't start a new request that would re-park this coroutine
	var payload := {
		"model": model,
		"messages": messages,
		"temperature": temperature,
		"max_tokens": LlmConfig.MAX_TOKENS if p_max_tokens < 0 else p_max_tokens,
		"cache_prompt": true,
	}
	# ToDo #173 — a REPRODUCIBLE sampler seed. See `_sampling_seed` for what it is derived from and why
	# each part has to be in there.
	if LlmConfig.SAMPLING_SEED:
		payload["seed"] = _sampling_seed()
	# Pin to this player's fixed KV slot (per stage) so its prompt cache is reused instead of being evicted
	# by another player's request (only meaningful on a multi-slot server; -1 lets the server pick). NEVER
	# pin the chat-authoring call: it targets a DIFFERENT server (CHAT_ENDPOINT) whose slots don't match.
	var use_slot := slot_stage2 if _stage_label == "stage2" else slot_stage1
	if use_slot >= 0 and _stage_label != "chat":
		payload["id_slot"] = use_slot
	if not grammar.is_empty():
		payload["grammar"] = grammar
	# LM-101: siehe LlmConfig.REASONING_FORMAT — ohne diesen Parameter scheitert JEDE Anfrage eines
	# Reasoning-Modells an der Grammatik, und zwar mit HTTP 500, nicht mit einer schlechten Antwort.
	if not LlmConfig.REASONING_FORMAT.is_empty():
		payload["reasoning_format"] = LlmConfig.REASONING_FORMAT
	elif force_json:
		payload["response_format"] = {"type": "json_object"}
	# else: free-form text (the chat-authoring pass) — no grammar, no JSON response_format.
	# Best-effort request hint to skip the <think> block (qwen3 has on/off only). NOT reliable on a
	# reasoning-capable instance — the real reasoning-off switch is server-side (see LlmConfig); left on
	# as a harmless hint that reinforces the reasoning-free deployment. Skipped for the chat-authoring call
	# (a non-qwen template that need not understand the kwarg).
	if LlmConfig.DISABLE_THINKING and send_think_hint:
		payload["chat_template_kwargs"] = {"enable_thinking": false}
	var body := JSON.stringify(payload)
	# Per-call telemetry: wall-clock timestamp, request bytes, response bytes, status, latency — appended
	# to the turn's eval record so connection drops can be correlated with size/timing.
	var call := {"ts": Time.get_datetime_string_from_system(), "stage": _stage_label,
		"req_bytes": body.to_utf8_buffer().size(), "resp_bytes": 0, "status": -1, "ms": 0}
	_turn_calls.append(call)
	var t_start := Time.get_ticks_msec()
	# Keep-alive is fine again. The old `Connection: close` header guarded against server-side idle
	# connections piling up to llama.cpp's connection limit (~turn 30 → result 2 / CANT_CONNECT), but
	# that pile-up was a symptom of the memory blow-up (fixed with jemalloc) plus many simultaneous
	# slots. On `--parallel 1` with one threaded in-flight request at a time there is at most one client
	# connection, so nothing accumulates — reusing it just skips a per-call TCP handshake.
	var err := _http.request(endpoint, ["Content-Type: application/json"],
		HTTPClient.METHOD_POST, body)
	if err != OK:
		return _chat_fail("request() error %d (endpoint unreachable? %s)" % [err, endpoint])
	var res: Array = await _http.request_completed  # [result, code, headers, body]
	# LM-86: a DELIBERATE cancellation lands here too: cancel_inflight() emits a synthetic RESULT_NO_RESPONSE
	# to unpark this coroutine (cancel_request() never emits the signal itself). Reporting that as a
	# chat failure turned every "back to the main menu" during an in-flight turn into a warning plus a
	# CHAT FAIL log line — an error message for a normal exit, which is worse than no message: it
	# trains the reader to ignore the ones that mean something. Bail quietly, and leave
	# `last_chat_error` alone so a REAL earlier error is not overwritten by the shutdown.
	#
	# The exception is bound to the deliberate abort, NEVER to the symptom: a RESULT_NO_RESPONSE that
	# arrives on its own is a genuine failure and is reported like any other. `_aborted` is set in
	# exactly one place (cancel_inflight), and both of its callers discard the controller right after
	# — _reset_llm_state frees it, _cancel_all_llm_inference runs only when quitting or tearing down a
	# simulation — so an aborted controller never lives on to swallow a later, real error.
	if _aborted:
		# Leave a trace so the log does not simply stop mid-turn — but as a fact, not as a failure.
		_log("CANCELLED", [], "deliberate abort (game left / app quitting)")
		return ""
	var http_result: int = int(res[0])
	var status: int = int(res[1])
	var raw := (res[3] as PackedByteArray).get_string_from_utf8()
	call["ms"] = Time.get_ticks_msec() - t_start
	call["status"] = status
	call["resp_bytes"] = (res[3] as PackedByteArray).size()
	if status != 200:
		# Most useful signal when the server rejects `grammar` or the payload: its error body.
		return _chat_fail("HTTP %d (result %d)%s: %s" % [status, http_result,
			" [grammar]" if not grammar.is_empty() else "", raw.substr(0, 400)])
	var parsed = _json_parse_quiet(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("choices"):
		return _chat_fail("200 but unparseable/no choices: %s" % raw.substr(0, 400))
	var choices = parsed["choices"]
	if typeof(choices) != TYPE_ARRAY or choices.is_empty():
		return _chat_fail("200 but empty choices: %s" % raw.substr(0, 400))
	var choice0: Dictionary = choices[0]
	var msg: Dictionary = choice0.get("message", {})
	var content := str(msg.get("content", ""))
	# Diagnose empty content: was it cut off mid-reasoning? llama.cpp puts a reasoning model's think
	# block in `reasoning_content`; if generation hit the token cap THERE, `content` stays empty.
	if content.strip_edges().is_empty():
		var fr := str(choice0.get("finish_reason", "?"))
		var reasoning := str(msg.get("reasoning_content", ""))
		var usage = parsed.get("usage", {})
		_chat_fail("empty content — finish_reason=%s, reasoning_content=%d chars, completion_tokens=%s, max=%d%s" % [
			fr, reasoning.length(), str(usage.get("completion_tokens", "?")), LlmConfig.MAX_TOKENS,
			" (LIKELY hit token cap during reasoning — raise MAX_TOKENS or shorten thinking)" if fr == "length" else ""])
		# Salvage only if the model actually FINISHED (content went into reasoning_content) — then the
		# doctrine/orders JSON sits at the end of the reasoning. If it hit the cap (length), reasoning is
		# truncated with no final JSON, so don't return that bloat; retry/fallback handles it.
		if fr != "length" and not reasoning.strip_edges().is_empty():
			return reasoning
		return ""
	return content


## Record + log a _chat failure reason and return "" (the caller's failure signal).
func _chat_fail(reason: String) -> String:
	last_chat_error = reason
	push_warning("LlmAiController: chat failed — " + reason)
	_log("CHAT FAIL", [], reason)
	return ""


## Endpoint that serves the GBNF-constrained calls (both order stages) — the single reasoning-free primary
## instance (:8001). Kept as a named helper so the call sites read intent-first.
func _grammar_ep() -> String:
	return LlmConfig.ENDPOINT


## Map the model's order JSON onto the engine order contract, validating every id against the
## FoW state. The engine (_build_fleet_order) decides amounts. Returns null if the JSON is unusable.
## `stats` (out) is filled with proposed/accepted counts per category — the illegal-order signal.
func _map_orders(content: String, state: Dictionary, stats: Dictionary = {}):
	var json_str := _extract_json(content)
	if json_str.is_empty():
		return null
	var data = _json_parse_quiet(json_str)
	if typeof(data) != TYPE_DICTIONARY:
		return null
	var acc := {"attacks": 0, "expansions": 0, "reinforce": 0, "production": 0, "stations": 0, "shields": 0}
	var rs: Ruleset = state.get("ruleset", null)  # FUT-45 P2: drop orders for disabled modules
	if rs == null:
		rs = Ruleset.new()

	# Index owned systems by id; collect legal ATTACKABLE targets (known, not self, not ally).
	var owned_by_id: Dictionary = {}
	for sys in state.get("owned_systems", []):
		if not is_instance_valid(sys):
			continue  # a StarSystem freed under us (game torn down mid-turn) — skip defensively
		owned_by_id[sys.system_id] = sys
	var pid: int = state.get("player_id", -1)
	var ally_ids: Array = AiController._get_ally_ids(pid, state.get("alliances", []))
	var attackable: Dictionary = {}
	for k in state.get("known_systems", []):
		var o: int = int(k.get("owner_id", -1))
		if o != pid and not (o in ally_ids):
			attackable[int(k.get("system_id", -1))] = true

	var fleet_orders: Array = []
	var seen_sources: Dictionary = {}  # one fleet per source system this turn

	# Attacks: may carry bombers and/or be a raid (hit-and-run).
	for mv in data.get("attacks", []):
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		var from_id: int = int(mv.get("from", -1))
		var to_id: int = int(mv.get("to", -1))
		if not owned_by_id.has(from_id) or seen_sources.has(from_id) or not attackable.has(to_id):
			continue
		var bf: float = 1.0 if bool(mv.get("bombers", false)) else 0.0
		var order: Dictionary = AiController._build_fleet_order(owned_by_id[from_id], to_id,
			LlmPromptBuilder.ATTACK_FRACTION, bf, LlmPromptBuilder.ATTACK_GARRISON)
		if not order.is_empty():
			if rs.raid_mode and bool(mv.get("raid", false)):  # FUT-45 P2: no raids when the module is off
				order["raid"] = true
			fleet_orders.append(order)
			seen_sources[from_id] = true
			acc["attacks"] += 1

	# Expansions: fighters only, into reachable neutral/enemy targets.
	for mv in data.get("expansions", []):
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		var from_id: int = int(mv.get("from", -1))
		var to_id: int = int(mv.get("to", -1))
		if not owned_by_id.has(from_id) or seen_sources.has(from_id) or not attackable.has(to_id):
			continue
		var order: Dictionary = AiController._build_fleet_order(owned_by_id[from_id], to_id,
			LlmPromptBuilder.ATTACK_FRACTION, 0.0, LlmPromptBuilder.ATTACK_GARRISON)
		if not order.is_empty():
			fleet_orders.append(order)
			seen_sources[from_id] = true
			acc["expansions"] += 1

	# Reinforce: move fighters between your OWN systems (lower garrison, no bombers).
	for mv in data.get("reinforce", []):
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		var from_id: int = int(mv.get("from", -1))
		var to_id: int = int(mv.get("to", -1))
		if not owned_by_id.has(from_id) or seen_sources.has(from_id):
			continue
		if not owned_by_id.has(to_id) or to_id == from_id:
			continue
		var order: Dictionary = AiController._build_fleet_order(owned_by_id[from_id], to_id, 0.75, 0.0, 2)
		if not order.is_empty():
			fleet_orders.append(order)
			seen_sources[from_id] = true
			acc["reinforce"] += 1

	var production_changes: Array = []
	for pc in data.get("production", []):
		if typeof(pc) != TYPE_DICTIONARY:
			continue
		var sid: int = int(pc.get("system", -1))
		if not owned_by_id.has(sid):
			continue
		var mode = _mode_from_string(str(pc.get("mode", "")))
		if mode >= 0:
			production_changes.append({"system_id": sid, "mode": mode})
			acc["production"] += 1

	# Stations (FUT-37 §27 / #134 P1): {"build": <idx into the offered STATION OPTIONS>} or
	# {"battery": <own operative station id>}. build index -> the position stashed by tool_options.
	var station_actions: Array = []
	var station_positions: Array = state.get("_station_build_positions", [])
	# Own operative station ids (for battery validation; apply re-checks room/building).
	var own_station_ids: Dictionary = {}
	for st in state.get("own_stations", []):
		if st.get("operative", false):
			own_station_ids[int(st.get("id", -1))] = true
	var built_station := false  # at most one BUILD per turn (material-expensive; mirrors heuristic cadence)
	var station_batteries_seen: Dictionary = {}
	for sa in (data.get("stations", []) if rs.stations else []):  # FUT-45 P2: stations module gate
		if typeof(sa) != TYPE_DICTIONARY:
			continue
		if sa.has("build") and not built_station:
			var bidx: int = int(sa.get("build", -1))
			if bidx >= 0 and bidx < station_positions.size():
				station_actions.append({"type": "build_station", "position": station_positions[bidx]})
				built_station = true
				acc["stations"] += 1
		elif sa.has("battery"):
			var bsid: int = int(sa.get("battery", -1))
			if own_station_ids.has(bsid) and not station_batteries_seen.has(bsid):
				station_actions.append({"type": "build_battery", "station_id": bsid})
				station_batteries_seen[bsid] = true
				acc["stations"] += 1

	# Shields (FUT-37 §27 / #134 P2): {"activate": <idx into SHIELD OPTIONS>} -> a production change on the
	# SOURCE system that enters SHIELD_ACTIVATE toward the partner (system or station). This overrides any
	# normal production on that source (one production mode per system per turn), so drop the collision.
	var shield_opts: Array = state.get("_shield_options", [])
	var shield_source_ids: Dictionary = {}
	var shields_seen: Dictionary = {}
	for sh in (data.get("shields", []) if rs.shields else []):  # FUT-45 P2: shields module gate
		if typeof(sh) != TYPE_DICTIONARY:
			continue
		var sidx: int = int(sh.get("activate", -1))
		if sidx < 0 or sidx >= shield_opts.size():
			continue
		var opt = shield_opts[sidx]
		var src: int = int(opt["source_sys"])
		if shields_seen.has(sidx) or shield_source_ids.has(src):
			continue  # one activation per source per turn
		shields_seen[sidx] = true
		shield_source_ids[src] = true
		if bool(opt["is_station"]):
			production_changes.append({"system_id": src, "shield_partner_station": int(opt["station_id"])})
		else:
			production_changes.append({"system_id": src, "shield_partner": int(opt["partner"])})
		acc["shields"] += 1
	# A shield source must not also carry a normal production mode this turn — drop the collision.
	if not shield_source_ids.is_empty():
		production_changes = production_changes.filter(func(pc):
			return pc.has("shield_partner") or pc.has("shield_partner_station") \
				or not shield_source_ids.has(int(pc.get("system_id", -1))))

	# Proposed (raw arrays) vs accepted — the gap is the model's illegal/redundant-order rate.
	var prop := {
		"attacks": (data.get("attacks", []) as Array).size(),
		"expansions": (data.get("expansions", []) as Array).size(),
		"reinforce": (data.get("reinforce", []) as Array).size(),
		"production": (data.get("production", []) as Array).size(),
		"stations": (data.get("stations", []) as Array).size(),
		"shields": (data.get("shields", []) as Array).size(),
	}
	stats["proposed"] = prop
	stats["accepted"] = acc
	stats["dropped"] = {
		"attacks": prop["attacks"] - acc["attacks"],
		"expansions": prop["expansions"] - acc["expansions"],
		"reinforce": prop["reinforce"] - acc["reinforce"],
		"production": prop["production"] - acc["production"],
		"stations": prop["stations"] - acc["stations"],
		"shields": prop["shields"] - acc["shields"],
	}

	# Persist for next-turn FoW delta + carry persona; doctrine persistence comes with stage 1.
	var ai_state: Dictionary = state.get("new_ai_state", {})
	ai_state["prev_system_memory"] = state.get("player_mem", {}).duplicate(true)
	ai_state["llm_persona"] = persona_key

	return {
		"production_changes": production_changes,
		"fleet_orders": fleet_orders,
		"station_actions": station_actions,
		"patrol_orders": [],
		"intercept_orders": [],
		"ai_state": ai_state,
		"diplomacy_actions": [],
	}


## Append the prompt/response to the log file (full content) + a short console marker.
static var _log_path_announced := false
func _log(header: String, messages: Array, response: String) -> void:
	if not LlmConfig.LOG_PROMPTS:
		return
	var body := "\n===== %s @ %s =====\n" % [header, Time.get_datetime_string_from_system()]
	for m in messages:
		body += "[%s]\n%s\n" % [m.get("role", "?"), m.get("content", "")]
	if not response.is_empty():
		body += response + "\n"
	var f := FileAccess.open(LlmConfig.LOG_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(LlmConfig.LOG_PATH) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_string(body)
		f.close()
	if not _log_path_announced:
		_log_path_announced = true
		print("[LLM] logging prompts/responses to: ", ProjectSettings.globalize_path(LlmConfig.LOG_PATH))
	print("[LLM] ", header, response.substr(0, 80) if not response.is_empty() else "")


## Append one JSON object (the per-turn eval record) as a line to the JSONL eval log.
func _log_eval(rec: Dictionary) -> void:
	if not LlmConfig.EVAL_LOG:
		return
	rec["ts"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(LlmConfig.EVAL_LOG_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(LlmConfig.EVAL_LOG_PATH) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(JSON.stringify(rec))
		f.close()


## Parse JSON WITHOUT Godot's global error spam. JSON.parse_string() reports malformed input via
## ERR_FAIL_V_MSG ("Parse JSON failed. Error at line N: …"), which floods the console — but LLM output is
## occasionally slightly malformed and every caller here already handles the null/empty result via a
## fallback or the doctrine retry ladder. An instance parse returns the error quietly instead. Returns
## the parsed value, or null on any parse error.
func _json_parse_quiet(s: String) -> Variant:
	var j := JSON.new()
	if j.parse(s) != OK:
		return null
	return j.get_data()


## Extract the first balanced {...} JSON object from a model response that may also contain
## reasoning text (Qwen <think>…</think>), markdown fences, or trailing commentary. Returns "" if none.
func _extract_json(content: String) -> String:
	var t := content
	# Strip <think>…</think> reasoning blocks (their braces would confuse the scan).
	while true:
		var ts := t.find("<think>")
		if ts == -1:
			break
		var te := t.find("</think>", ts)
		if te == -1:
			break  # unterminated think → leave as-is; the brace scan finds the first JSON object
		t = t.substr(0, ts) + t.substr(te + 8)
	# Scan for the first balanced top-level object (string-aware).
	var start := t.find("{")
	if start == -1:
		return ""
	var depth := 0
	var in_str := false
	var esc := false
	for i in range(start, t.length()):
		var ch := t[i]
		if in_str:
			if esc:
				esc = false
			elif ch == "\\":
				esc = true
			elif ch == "\"":
				in_str = false
		elif ch == "\"":
			in_str = true
		elif ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return t.substr(start, i - start + 1)
	return ""  # unbalanced / truncated


## Best-effort parse of the Stage 1 doctrine. Advisory only (continuity + logging), so a malformed
## doctrine never aborts the turn — Stage 2 still runs with the raw text in the conversation. Returns
## an empty dict if nothing usable was found.
## ToDo #17 (A/B arm B): take the fused {"doctrine": {...}, "orders": {...}} answer apart into the two JSON
## strings the existing parsers expect, so arm B reuses _parse_doctrine / _parse_diplomacy / _parse_chat_message
## / _map_orders unchanged and the two arms cannot diverge in how an answer is interpreted. Returns {} on a
## malformed answer, which lands on the same empty-doctrine retry-then-fallback path as a bad Stage 1.
func _split_single_call(raw: String) -> Dictionary:
	var json_str := _extract_json(raw)
	if json_str.is_empty():
		return {}
	var data = _json_parse_quiet(json_str)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var doc = data.get("doctrine", null)
	var ord = data.get("orders", null)
	if typeof(doc) != TYPE_DICTIONARY or typeof(ord) != TYPE_DICTIONARY:
		return {}
	return {"doctrine": JSON.stringify(doc), "orders": JSON.stringify(ord)}


func _parse_doctrine(content: String) -> Dictionary:
	var json_str := _extract_json(content)
	if json_str.is_empty():
		return {}
	var data = _json_parse_quiet(json_str)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	# FUT-47 B: subjective per-player notes (may be absent — diplomacy off, or nothing to say).
	var notes: Array = []
	for n in data.get("notes", []):
		if typeof(n) != TYPE_DICTIONARY:
			continue
		var p: int = int(n.get("p", -1))
		var trust: String = str(n.get("trust", "")).strip_edges().to_lower()
		var why: String = str(n.get("why", "")).strip_edges()
		if p < 0 or not (trust in LlmPromptBuilder.TRUST_LEVELS):
			continue
		notes.append({"p": p, "trust": trust, "why": why.substr(0, LlmPromptBuilder._NOTE_MAX_LEN)})
	return {
		"posture": str(data.get("posture", "")),
		"primary_target_owner": int(data.get("primary_target_owner", -1)),
		"production_stance": str(data.get("production_stance", "")),
		"reason": str(data.get("reason", "")),
		# ToDo #112 — carried so the DECISION is measurable, not just its effect. The binding happens in
		# _parse_diplomacy off the raw content; without this line the field would work and be invisible.
		"seek_ally": bool(data.get("seek_ally", true)),
		# ToDo #119 — the reason for SEEKING one, present only when the answer is yes (the speak/message
		# shape). A justification forced on every "no" would produce boilerplate that looks like thought.
		"ally_why": str(data.get("ally_why", "")),
		"notes": notes,
	}


## FUT-37 Phase 1: extract the Stage-1 "diplomacy" list and map it to engine diplomacy_actions
## ({type, partner_id|negotiation_id|alliance_id}). Invalid/unknown ids are ignored at apply time.
func _parse_diplomacy(content: String, state: Dictionary = {}) -> Array:
	var json_str := _extract_json(content)
	if json_str.is_empty():
		return []
	var data = _json_parse_quiet(json_str)
	if typeof(data) != TYPE_DICTIONARY:
		return []
	var raw = data.get("diplomacy", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	# Valid ids for THIS player, to drop spurious approve/cancel/terminate. The model repeatedly re-approves
	# an already-formed alliance id (al_N, lifted from the terminate option) or a hallucinated id every turn;
	# apply ignores them, but they clutter the record and waste the diplomacy slot. Only filter when we have
	# state (LLM path); empty state = no filtering (backward-compatible).
	var pid: int = int(state.get("player_id", -1))
	var has_state: bool = pid >= 0
	# FUT-37 opening gate: no forming a NEW alliance before the player has real intel (past the opening turns
	# AND a rival scouted). Enforced here too because negotiate takes a free-typed player id that never went
	# through the options list, so the prompt gate alone can't stop it. terminate/cancel stay allowed.
	var allow_new: bool = (not has_state) or LlmPromptBuilder.alliance_proposals_allowed(state)
	# ToDo #112 — `seek_ally` is BINDING, exactly as `speak` gates `message`. A field the engine ignores
	# is decoration, and the point of it is to make "stay independent" an answer the model has to give
	# rather than the mere absence of a proposal (the #95 shape, one end earlier).
	var seek: bool = bool(data.get("seek_ally", true))   # missing field = old behaviour, nothing breaks
	if not seek:
		allow_new = false
	var valid_offers: Dictionary = {}
	for neg in state.get("negotiations", []):
		if int(neg.get("player_a", -1)) == pid or int(neg.get("player_b", -1)) == pid:
			valid_offers[str(neg.get("negotiation_id", ""))] = true
	# #95: take the alliance ids from diplomacy_id_sets, NOT from state.alliances directly — that function
	# applies the event gate, and the parser has to agree with the prompt and the grammar or the gate leaks
	# on the one path that does not go through GBNF.
	var valid_alliances: Dictionary = {}
	var valid_partners: Dictionary = {}
	if has_state:
		var sets: Dictionary = LlmPromptBuilder.diplomacy_id_sets(state)
		for aid in sets["alliance_ids"]:
			valid_alliances[str(aid)] = true
		# ToDo #109 — `negotiate` was checked against NOTHING but the opening gate and "is it an int".
		# Every other action validates against its own set; this one took a free-typed player id, so every
		# rule that lives in the options list leaked: the AL-63 cooldown, may_negotiate (same bloc, notice
		# period, the AL-01b cap) and the one-application-at-a-time queue. Measured: a player terminated
		# at T7 and proposed to the same partner again at T12, inside its own cooldown.
		#
		# ⚠ Third instance of one pattern in this feature — #45 (engine rejected, prompt kept offering),
		# #105 (rule written in one path only), and now the parser disagreeing with both. The set comes
		# from diplomacy_id_sets so prompt, grammar and parser cannot drift, exactly as #95 did for
		# alliance_ids.
		for pidx in sets["partner_ids"]:
			valid_partners[str(int(pidx))] = true

	var actions: Array = []
	var seen: Dictionary = {}  # "type|id" -> true
	for a in raw:
		if typeof(a) != TYPE_DICTIONARY:
			continue
		var t := str(a.get("type", ""))
		var ids := str(a.get("id", "")).strip_edges()
		if ids.is_empty():
			continue
		# The GBNF alternation constrains each id to its type but cannot enforce set semantics, so the
		# model can still list the same action twice (observed: approve on the same offer three times in
		# one list). Applying it twice is at best a no-op, so keep the first and drop the repeats.
		var key := t + "|" + ids
		if seen.has(key):
			continue
		seen[key] = true
		if t == "negotiate" and ids.is_valid_int() and allow_new \
				and (not has_state or valid_partners.has(str(ids.to_int()))):
			# FUT-49 Stufe 4 (AL-96) — the two contract numbers, clamped through the same rule the human UI
			# and the MP wire go through. A MISSING field means the default, which is the structurally
			# reachable rest position §7.9 asks for: the model does not have to choose a term to make a
			# proposal, so filling the slot stays a decision instead of a reflex.
			actions.append({"type": "negotiate", "partner_id": ids.to_int(), "why": str(a.get("why", "")),
				"notice_rounds": AllianceRules.clamp_notice(
					int(a.get("notice", ShipTypes.ALLIANCE_NOTICE_MID))),
				"term_rounds": AllianceRules.clamp_term(
					int(a.get("term", ShipTypes.ALLIANCE_TERM_DEFAULT))),
				"offer_f": maxi(0, int(a.get("offer_f", 0))), "offer_b": maxi(0, int(a.get("offer_b", 0))),
				"demand_f": maxi(0, int(a.get("demand_f", 0))), "demand_b": maxi(0, int(a.get("demand_b", 0))),
				# FUT-49 Stufe 5 (AL-103) — "show" is what I let them see of me, "see" is what I want of
				# them. Same rest position as the contract numbers: a MISSING field means UNSET, so the
				# pact falls back to the default level and filling the slot stays a decision (§7.9).
				# ⚠ UNSET must survive the clamp — clamping it here would turn "said nothing" into level 0.
				"telemetry_grant": (AllianceRules.clamp_telemetry(int(a["show"]))
					if a.has("show") else ShipTypes.TELEMETRY_UNSET),
				"telemetry_demand": (AllianceRules.clamp_telemetry(int(a["see"]))
					if a.has("see") else ShipTypes.TELEMETRY_UNSET)})
		elif t == "approve" and allow_new and (not has_state or valid_offers.has(ids)):
			actions.append({"type": "approve", "negotiation_id": ids, "why": str(a.get("why", ""))})
		elif t == "cancel" and (not has_state or valid_offers.has(ids)):
			actions.append({"type": "cancel", "negotiation_id": ids, "why": str(a.get("why", ""))})
		elif t == "terminate" and (not has_state or valid_alliances.has(ids)):
			actions.append({"type": "terminate", "alliance_id": ids, "why": str(a.get("why", ""))})
		elif t == "affirm" and (not has_state or valid_alliances.has(ids)):
			# #95: standing by the pact. Deliberately a no-op on the map — it exists so that "keep the
			# alliance" is a move the model can make, not merely the absence of one. See _diplo_rules.
			actions.append({"type": "affirm", "alliance_id": ids, "why": str(a.get("why", ""))})
	return actions


## FUT-37: true when somebody sent US a direct (1:1) message after `since_turn` — the one case where the
## chat throttle steps aside. Broadcasts (recipient_id == -1) do NOT count: they are not addressed to us,
## and treating them as an invitation to answer is exactly the chatter the throttle is meant to cut.
static func _addressed_since(chat: Array, pid: int, since_turn: int) -> bool:
	for m in chat:
		if int(m.get("recipient_id", -1)) == pid and int(m.get("sender_id", -1)) != pid \
				and int(m.get("turn", -1)) > since_turn:
			return true
	return false


## FUT-37 Phase 2: extract an optional Stage-1 "message" -> {text, recipient_id}, or {} if none/empty.
func _parse_chat_message(content: String) -> Dictionary:
	var json_str := _extract_json(content)
	if json_str.is_empty():
		return {}
	var data = _json_parse_quiet(json_str)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	# Structural gate (FUT-37): a message is delivered ONLY when the model set "speak": true. The grammar
	# already omits "message" unless speak is true; this is the belt-and-suspenders check for any non-grammar path.
	if not bool(data.get("speak", false)):
		return {}
	var m = data.get("message", null)
	if typeof(m) != TYPE_DICTIONARY:
		return {}
	var text := str(m.get("text", "")).strip_edges()
	if text.is_empty():
		return {}
	if text.length() > 240:
		text = text.substr(0, 240)
	return {"text": text, "recipient_id": int(m.get("to", -1))}


## Chat-text offload (FUT-37): author the final chat line on the larger prose model (CHAT_ENDPOINT) from
## qwen's message INTENT plus persona / relationship / recent thread. Returns the cleaned line, or "" on any
## failure (caller then keeps qwen's own text). One grammar-free, size-capped call; no KV pinning.
func _author_chat_text(speaker_id: int, recipient_id: int, intent_text: String,
		state: Dictionary, chat: Array, doctrine: Dictionary = {}) -> String:
	if intent_text.strip_edges().is_empty():
		return ""
	var messages := LlmPromptBuilder.chat_authoring_messages(persona_key, speaker_id, recipient_id,
		intent_text, state, chat, doctrine)
	_stage_label = "chat"
	# Big prose model if configured (:8003); else fall back to the PRIMARY instance (:8001, the small model)
	# for a DEDICATED grammar-free authoring call instead of qwen's inline Stage-1 text — a separate call at
	# CHAT_TEMPERATURE (0.85, > the 0.7 doctrine temp) with no GBNF straitjacket on the prose. Send the
	# think-off hint only when hitting the primary (reasoning-free qwen); the llama template need not know it.
	var big: bool = LlmConfig.chat_authoring_enabled()
	var ep: String = LlmConfig.CHAT_ENDPOINT if big else LlmConfig.ENDPOINT
	var mdl: String = LlmConfig.CHAT_MODEL if big else LlmConfig.MODEL
	# This stage was the one prompt never written to the log, which made it unverifiable — the standing
	# block (FUT-47 B) is handed to the prose model here and nowhere else.
	_log("player %d CHAT AUTHORING → %s" % [speaker_id, "all" if recipient_id < 0 else "p%d" % recipient_id],
		messages, "")
	var raw: String = await _chat(messages, "", LlmConfig.CHAT_TEMPERATURE, ep, mdl,
		false, LlmConfig.CHAT_MAX_TOKENS, not big)
	_log("player %d CHAT AUTHORING RESPONSE" % speaker_id, [],
		raw if not raw.is_empty() else "(empty / request failed)")
	if raw.strip_edges().is_empty():
		return ""
	return _clean_authored(raw)


## Tidy a prose model's chat line: strip any <think> block, wrapping quotes, a leading "You:"/"pN:" speaker
## tag it may prepend, and newlines; cap to the 240-char delivery limit (matches _parse_chat_message).
func _clean_authored(raw: String) -> String:
	var t := raw
	var ts := t.find("<think>")
	if ts != -1:
		var te := t.find("</think>", ts)
		t = (t.substr(0, ts) + t.substr(te + 8)) if te != -1 else t.substr(0, ts)
	t = t.strip_edges()
	# Drop a leading speaker tag the model sometimes adds ("You: …", "p3: …", "Warlord: …").
	var colon := t.find(":")
	if colon > 0 and colon <= 12 and not t.substr(0, colon).contains(" "):
		t = t.substr(colon + 1).strip_edges()
	# Unwrap surrounding quotes.
	if t.length() >= 2 and (t[0] == "\"" or t[0] == "'") and t[t.length() - 1] == t[0]:
		t = t.substr(1, t.length() - 2).strip_edges()
	t = t.replace("\n", " ").replace("  ", " ").strip_edges()
	if t.length() > 240:
		t = t.substr(0, 240)
	return t


## A doctrine is usable only if it parsed AND carries a real posture. An empty dict (unparseable) or a
## hollow JSON with a blank posture means the Stage-1 reasoning overflowed and left no direction — the
## caller retries rather than run Stage-2 blind.
func _doctrine_ok(d: Dictionary) -> bool:
	return not d.is_empty() and not str(d.get("posture", "")).strip_edges().is_empty()


func _mode_from_string(m: String) -> int:
	match m.to_lower():
		"fighters": return StarSystem.ProductionMode.FIGHTERS
		"bombers": return StarSystem.ProductionMode.BOMBERS
		"upgrade": return StarSystem.ProductionMode.UPGRADE
		"battery": return StarSystem.ProductionMode.BATTERY_BUILD
	return -1


func _fallback(player_id: int, tactic: int, p_systems: Array, fleets: Array,
		p_system_memory: Dictionary, p_shield_lines: Array, p_shield_activations: Array,
		p_stations: Array, p_ai_state: Dictionary, p_combat_reports: Array, p_current_turn: int,
		p_alliances: Array, p_negotiations: Array, p_players_info: Array, p_contested_ids: Array,
		p_next_contested_rotation_turn: int) -> Dictionary:
	# BALANCED is a sane heuristic stand-in for an LLM player's tactic slot.
	var result: Dictionary = AiController.execute_turn(player_id, Player.AiTactic.BALANCED, p_systems, fleets,
		p_system_memory, p_shield_lines, p_shield_activations, p_stations, p_ai_state,
		p_combat_reports, p_current_turn, p_alliances, p_negotiations, p_players_info,
		p_contested_ids, p_next_contested_rotation_turn, victory_condition, allied_victory)
	# Diplomacy is deferred for LLM players — the heuristic would otherwise propose/accept alliances on
	# a fallback turn, silently allying the LLM player (FUT-37: LLM does no diplomacy yet).
	result["diplomacy_actions"] = []
	return result
